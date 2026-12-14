# 🧠 NEETHI RAG Architecture

## Current Implementation (HuggingFace + ChromaDB + Groq)

### Overview

The current RAG (Retrieval-Augmented Generation) pipeline is designed to answer Indian legal questions by combining retrieval from a vector database with LLM generation via Groq's LLaMA 3.1 model.

### Architecture Diagram

```mermaid
graph LR
    A[User Query] -->|POST /chat| B[FastAPI Backend]
    B --> C[Embedding Model]
    C -->|384-dim vector| D[ChromaDB Vector Store]
    D --> E[Similarity Search]
    E --> F[Top-k Retrieval]
    F --> G[Prompt Construction]
    G --> H[Groq LLaMA 3.1]
    H --> I[JSON Response]
    I -->|Display| J[Next.js Frontend]
```

### Step-by-Step Pipeline

#### 1. Question Embedding

- **Model**: `sentence-transformers/all-MiniLM-L6-v2` (HuggingFace)
- **Input**: Natural language legal question (e.g., "What is Section 498A of IPC?")
- **Output**: 384-dimensional float vector
- **Library**: `langchain_huggingface` or `sentence-transformers`
- **Code Reference**: `rag_pipeline.py` → `get_embedding()` function

```python
from langchain_huggingface import HuggingFaceEmbeddings

embeddings = HuggingFaceEmbeddings(
    model_name="sentence-transformers/all-MiniLM-L6-v2",
    model_kwargs={"device": "cpu"},
)

def get_embedding(question: str) -> list[float]:
    return embeddings.embed_query(question)
```

#### 2. Vector Retrieval

- **Database**: ChromaDB (persistent, local directory: `rag/chroma_db/`)
- **Index**: Flat inner product (default) — sufficient for ~10k documents
- **Search Parameter**: `k=6` (retrieve top 6 most similar chunks)
- **Similarity Metric**: Cosine similarity (automatically handled by embeddings being normalized)

```python
from langchain_chroma import Chroma

vectorstore = Chroma(
    persist_directory="./chroma_db",
    embedding_function=embeddings,
)

def retrieve_docs(question: str, k: int = 6):
    return vectorstore.similarity_search(question, k=k)
```

#### 3. Prompt Construction

- **Format**: Few-shot prompt with legal document context + question
- **Template**:

```text
You are a legal assistant trained on Indian law. Use the provided context to answer the user's question accurately and in plain language. If the answer is not in the context, say "I couldn't find specific information about this in my legal database. Please consult a qualified advocate."

Context: {context_str}

Question: {question}

Answer:
```

- **Context**: Concatenated page-content chunks from top-6 retrieval
- **Max tokens**: ~1500 tokens context window (LLaMA 3.1 8B)

#### 4. LLM Generation

- **Provider**: Groq (cloud-hosted, lightning-fast inference)
- **Model**: `llama3-1-8b-instant` (or `llama3-70b-versatile` for higher quality)
- **Temperature**: 0.3 (deterministic legal answers)
- **Max tokens**: 512 (concise legal explanations)

```python
from langchain_groq import ChatGroq

llm = ChatGroq(
    model_name="llama3-1-8b-instant",
    temperature=0.3,
    groq_api_key=os.getenv("GROQ_API_KEY"),
)

def generate_answer(question: str, context: str) -> str:
    prompt = f"""Context: {context}

Question: {question}

Answer:"""
    response = llm.invoke(prompt)
    return response.content
```

#### 5. Response Formatting

- Output parsed as JSON: `{"answer": "..."}`
- Answer includes **Law**, **Key Points**, and **Explanation** sections
- Plain language, accessible to laypeople without legal background

---

## Proposed Architecture: pgvector + Postgres

### Motivation for Change

While ChromaDB works well for prototyping, production deployment faces these limitations:

| Limitation | ChromaDB | pgvector (Postgres) |
|---|---|---|
| **Persistence** | Separate DB process, backup/restore complex | Native Postgres backup/dump/restore |
| **Scalability** | Designed for <50k vectors; performance degrades | Postgres handles millions with proper indexing |
| **Transaction Safety** | No ACID guarantees for vector ops | Full transactional integrity |
| **SQL Integration** | Custom query language | Standard SQL + Postgres ecosystem |
| **Hosting** | VPS/Docker required | Any Postgres host (Supabase, Neon, Railway, etc.) |
| **Concurrency** | Single-process bottleneck | Connection pooling (PgBouncer) |

### Proposed pgvector Architecture

```mermaid
graph LR
    A[User Query] -->|POST /chat| B[FastAPI Backend]
    B --> C[Embedding Model]
    C -->|384-dim vector| D[Postgres with pgvector]
    D --> E[Vector Search]
    E --> F[Top-k Retrieval]
    F --> G[Prompt Construction]
    G --> H[Groq LLaMA 3.1]
    H --> I[JSON Response]
    I -->|Display| J[Next.js Frontend]
```

### Migration Roadmap

#### Phase 1: pgvector Extension Installation

```sql
-- Connect to Postgres
CREATE EXTENSION IF NOT EXISTS pgvector;

-- Create vector dimension index
CREATE TABLE legal_chunks (
    id SERIAL PRIMARY KEY,
    content TEXT NOT NULL,
    source_file TEXT,
    page_number INTEGER,
    embedding vector(384)
);

-- Create IVFFlat index for ~100k+ vectors
CREATE INDEX legal_chunks_embedding_idx
    ON legal_chunks USING ivfflat (embedding vector_cosine_ops)
    WITH (lists = 100);
```

#### Phase 2: Embedding Generation & Ingestion

```python
# Update ingestion pipeline to write to Postgres instead of ChromaDB
import psycopg2
from langchain_huggingface import HuggingFaceEmbeddings

embeddings = HuggingFaceEmbeddings(
    model_name="sentence-transformers/all-MiniLM-L6-v2",
)

def ingest_documents(docs: list[dict]):
    """Insert document chunks + embeddings into Postgres."""
    conn = psycopg2.connect(dsn=os.getenv("DATABASE_URL"))
    cur = conn.cursor()
    
    for doc in docs:
        emb = embeddings.embed_query(doc["content"])
        cur.execute(
            """INSERT INTO legal_chunks (content, source_file, page_number, embedding)
               VALUES (%s, %s, %s, %s)""",
            (doc["content"], doc.get("source"), doc.get("page"), emb)
        )
    
    conn.commit()
    cur.close()
    conn.close()
```

#### Phase 3: Retrieval Query Update

```python
import psycopg2
import os

def retrieve_docs_pg(question: str, k: int = 6):
    """Retrieve top-k similar chunks using pgvector cosine distance."""
    conn = psycopg2.connect(dsn=os.getenv("DATABASE_URL"))
    cur = conn.cursor()
    
    # Embed the question
    emb = embeddings.embed_query(question)
    
    cur.execute(
        """SELECT content, source_file, 
         1 - (embedding <=> %s) AS similarity
         FROM legal_chunks
         ORDER BY embedding <=> %s
         LIMIT %s""",
        (emb, emb, k)
    )
    
    results = cur.fetchall()
    cur.close()
    conn.close()
    return results
```

#### Phase 4: FastAPI Dependency Update

```python
# Replace langchain_chroma import with psycopg2
# Update get_retriever() to use raw psycopg2 queries
# No breaking changes to /chat endpoint - same JSON response format
```

#### Phase 5: Environment Updates

```env
# rag/.env
GROQ_API_KEY=your_groq_key
DATABASE_URL=postgresql://neethi_user:password@db.example.com:5432/neethi_db
```

### pgvector vs ChromaDB: Performance Comparison

| Metric | ChromaDB | pgvector |
|---|---|---|
| **Index Type** | Flat (linear scan) | IVFFlat (progressive) |
| **5k vectors** | ~50ms query | ~5ms query |
| **20k vectors** | ~200ms query | ~15ms query |
| **100k vectors** | ~2s query (slow) | ~50ms query (with indexing) |
| **Backup** | Manual export/import | `pg_dump` / `pg_restore` |
| **Connection Pooling** | Not applicable | PgBouncer ready |
| **SQL Features** | Limited | Full JOINs, aggregations, views |
| **Hosting** | Self-hosted Docker | Any Postgres provider |

### Trade-offs

**Advantages of pgvector:**
- ✅ Native Postgres integration → easier DevOps
- ✅ ACID transactions → safe concurrent updates
- ✅ Mature ecosystem → pgAdmin, psql, migration tools (Alembic)
- ✅ Scales to millions of vectors with IVFFlat
- ✅ No separate vector database to manage

**Disadvantages of pgvector:**
- ❌ Index construction requires sufficient data (lists parameter tuning)
- ❌ 384-dim vectors are relatively low-dimensional; IVFFlat may need higher lists count
- ❌ Requires Postgres deployment overhead (vs ChromaDB Docker container)
- ❌ Embedding generation still happens outside DB (LangChain handles this)

### Recommended Production Setup

```mermaid
graph TB
    subgraph "Infrastructure"
        direction TB
        FE[Next.js Frontend] -->|HTTPS| LB[Load Balancer]
        LB --> FE
        LB --> BE[FastAPI Container]
        BE --> PG[Postgres (pgvector)]
        BE --> CH[ChromaDB (optional hybrid)]
        PG -->|Vector Store| BE
    end
    
    style FE fill:#e3f2fd,stroke:#1976d2
    style BE fill:#e8f5e9,stroke:#2e7d32
    style PG fill:#fff3e0,stroke:#fb8c00
    style CH fill:#f3e5f5,stroke:#8e24aa
```

**Hybrid Approach** (recommended for transition):
- Keep ChromaDB for initial indexing/batch retrieval
- Layer pgvector for real-time/low-latency queries
- Use Postgres as the canonical source; ChromaDB as read-through cache
- Gradual migration: one document set at a time, compare results

### Migration Checklist

- [ ] Set up Postgres with pgvector extension
- [ ] Export existing ChromaDB embeddings to CSV/JSON
- [ ] Batch-insert into `legal_chunks` table
- [ ] Tune `lists` parameter for IVFFlat index (start with 100, adjust based on vector count)
- [ ] Update `rag_pipeline.py` to use psycopg2 queries
- [ ] Add `DATABASE_URL` to `.env`; keep `GROQ_API_KEY`
- [ ] Run integration tests: same question → same answer quality
- [ ] Monitor query latency; adjust `k` parameter if needed
- [ ] Document migration in `DEPLOYMENT.md`