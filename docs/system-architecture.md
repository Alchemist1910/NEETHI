# 🏗️ NEETHI System Architecture

## Overview

NEETHI is a full-stack AI-powered legal awareness platform that bridges the gap between Indian citizens and the legal system. The architecture follows a **modern SaaS fullstack pattern** with a Next.js 16 App Router frontend (single entry point at `app/`), Firebase authentication, and a Python FastAPI RAG backend.

---

## Frontend Architecture

### Technology Stack
- **Next.js 16** (App Router) — React 19 UI framework with file-based routing
- **TailwindCSS 4** — Utility-first styling with custom design tokens
- **Lucide React** — Icon library for consistent visual language
- **React Hook Form** — Form state management with Yup validation
- **TanStack Query** — Data fetching and state synchronization (if applicable)

### Directory Structure (Feature-Based)

```
NEETHI-webapp/
├ app/                        # Next.js 16 App Router (single entry point)
│   ├── page.tsx              # Homepage (NeethiLandingPage)
│   ├── layout.tsx            # Root layout with auth-aware Navbar
│   ├── Navbar.js             # Sticky navigation component
│   ├── AvatarUpload.js       # Avatar upload component
│   ├── EditProfileForm.js    # Profile edit form
│   ├── firebase.js           # Firebase Auth v9 + Firestore config
│   ├── globals.css           # Global styles (TailwindCSS 4)
│   ├── laveyers/             # Lawyer directory with filters
│   ├── legal-news/           # Legal news feed page
│   ├── login/                # Login form page
│   ├── register/             # Registration page
│   ├── profile/              # User profile page
│   ├── role/                 # Role selection page
│   ├── about/                # About NEETHI page
│   ├── admin-cleanup/        # Admin cleanup page
│   ├── chat/                 # AI Legal Chatbot page
│   └── api/                  # Next.js API routes (including POST /chat)
│
├ components/                 # Shared React components (ui primitives)
│   ├── shared/               # Cross-page components
│   │   └── navbar.tsx        # Auth-aware sticky navigation
│   ├── LawyerCard.tsx        # Lawyer card component
│   └── LegalNewsCard.tsx     # Legal news card component
│
├ lib/                        # Utility functions and integrations
│   └── firebase.js           # Firebase Auth v9 + Firestore config
│
├ public/                     # Static assets (images, SVGs, favicons)
├ package.json
├ next.config.ts
├ tsconfig.json
└ README.md
```

### Key Frontend Patterns

- **`use client`** — Client components for interactivity (chat, forms, data fetching)
- **`useEffect` + `onSnapshot`** — Real-time Firestore subscriptions for lawyers collection
- **`next/navigation`** — Router integration (`useRouter`, `usePathname`)
- **Tailwind utility-first** — No custom CSS files; all styling via classes
- **Responsive design** — Mobile-first with `sm:`, `md:`, `lg:`, `xl:` breakpoints
- **Accessible components** — Semantic HTML, focus-visible states, color contrast (>4.5:1)

### Navigation & Routing

- **Root layout** (`app/layout.tsx`) provides the base HTML structure
- **Navbar** — Sticky, shows/hides based on scroll, auth-aware (login/register vs profile/logout)
- **Path-based routing** — `/`, `/login`, `/register`, `/lawyers`, `/legal-news`, `/chat`, `/profile`
- **Query parameters** — Used for filter states in lawyer directory

### State Management

- **React `useState`** — Local component state for forms, modals, toggles
- **`onAuthStateChanged`** — Firebase auth state tracking
- **`onSnapshot`** — Real-time Firestore listeners (lawyers collection)
- **URL query params** — Filter state persistence in lawyer directory

---

## Backend Architecture

### Technology Stack
- **FastAPI** — Async Python REST API framework
- **Uvicorn** — ASGI server for production deployment
- **LangChain** — RAG orchestration framework
- **ChromaDB** — Vector database for document retrieval
- **HuggingFace Embeddings** — `all-MiniLM-L6-v2` (384-dimensional embeddings)
- **Groq API** — LLaMA 3.1 LLM inference (fast, low-latency)
- **GNews API** — Legal news aggregation

### RAG Pipeline Diagram

```mermaid
graph TD
    A[User Query] -->|POST /chat| B(FastAPI Backend)
    B --> C[Embed Question]
    C -->|HuggingFace MiniLM| D[ChromaDB Vector Store]
    D --> E[Retrieve Top-k Docs]
    E --> F[Generate Answer]
    F -->|Groq LLaMA 3.1| G[JSON Response]
    G -->|Display| H[Next.js Frontend]
```

### RAG Pipeline Steps

1. **Embedding**: User question → `all-MiniLM-L6-v2` (HuggingFace) → 384-dim vector
2. **Retrieval**: Vector similarity search in ChromaDB → top-k=6 most relevant documents
3. **Generation**: Prompt constructed with context + question → Groq LLaMA 3.1 → grounded answer
4. **Response**: JSON `{"answer": "..."}` returned to frontend

### API Endpoints

| Method | Endpoint | Description |
|---|---|---|
| `POST` | `/chat` | Submit legal question, receive AI-generated answer |
| `GET` | `/docs` | Interactive Swagger UI (auto-generated) |
| `GET` | `/openapi.json` | OpenAPI schema |

#### `POST /chat` Request Body

```json
{
  "question": "What is Section 498A of the Indian Penal Code?"
}
```

#### `POST /chat` Response

```json
{
  "answer": "**Law:** IPC Section 498A\n\n**Key Points:**\n• Deals with cruelty by husband or relatives...\n\n**Explanation:**\nThis section protects married women from domestic abuse and cruelty."
}
```

### News Scraping Pipeline

- **`rss-parser`** — Subscribes to legal news RSS feeds (Bar & Bench, Live Law, etc.)
- **`cheerio`** — Falls back to HTML scraping for non-RSS sources
- **Scheduled task** — Updates legal news feed every 6 hours
- **Deduplication** — By title + published date to prevent duplicates

### Authentication Flow

```mermaid
sequenceDiagram
    participant User
    participant Frontend as Next.js Frontend
    participant Auth as Firebase Auth
    participant Firestore as Firestore DB

    User->>Frontend: Visit /login or /register
    Frontend->>Auth: signInWithEmail/password or createUser
    Auth-->>Frontend: JWT token + user metadata
    Frontend->>Firestore: onSnapshot(listeners for lawyers/)
    Auth-->>Frontend: Protected routes (middleware-style)
    Frontend->>Auth: signOut on logout click
```

### Data Flow: Lawyer Directory

1. Firestore `lawyers` collection → only documents with `role === "lawyer"`
2. `onSnapshot` listener subscribes to real-time changes
3. Client filters by specialization, location, availability
4. Cards rendered with avatar URLs from dicebear API

### Data Flow: AI Chat

1. User types question → POST `/chat` to FastAPI
2. FastAPI embeds question via HuggingFace
3. ChromaDB retrieval → LLM generation via Groq
4. JSON response → displayed in chat interface

---

## Design System

### Color Tokens (Tailwind)

| Token | Value | Usage |
|---|---|---|
| `bg-primary` | `#0a0a0a` | Primary background (dark mode) |
| `bg-secondary` | `#151515` | Secondary cards/sections |
| `bg-accent` | `#111` | Lawyer card base |
| `text-on-primary` | `#ffffff` | Primary text color |
| `text-secondary` | `#a0a0a0` | Secondary text/muted |
| `border-white/10` | `rgba(255,255,255,0.1)` | Subtle borders |
| `green-500/20` | `rgba(34,197,94,0.2)` | Online badge |
| `blue-500/20` | `rgba(96,165,250,0.2)` | Role badge |

### Typography Scale

| Scale | CSS Equivalent | Usage |
|---|---|---|
| `text-[1rem]` | `font-size: 1rem` | Body copy |
| `text-lg` | `font-size: 1.125rem` | Section headers |
| `text-2xl` | `font-size: 1.5rem` | Page headings |
| `text-4xl` | `font-size: 2.25rem` | Hero main heading |
| `text-6xl` | `font-size: 3.75rem` | Main wordmark |
| `font-black` | `font-weight: 900` | Display/headings |
| `font-medium` | `font-weight: 500` | Subtext/labels |

### Spacing System (8-point grid)

- `px`, `0.5`, `1`, `2`, `3`, `4`, `6`, `8`, `10`, `12`, `16`, `20`, `24`, `32`
- All margins/paddings are multiples of `0.25rem` (4px)

### Component Variants

Buttons:
- `bg-white text-black` — Primary (filled)
- `bg-transparent border-2 border-white` — Secondary (outline)
- `hover:bg-gray-200 hover:text-black` — Hover state

Cards:
- `bg-[#111] rounded-3xl overflow-hidden shadow-lg` — Lawyer card
- `bg-[#1a1a1a] rounded-2xl overflow-hidden` — News card
- `border border-white/5` — Subtle border style

---

## Deployment Architecture

### Development

```bash
# Frontend
cd neethi-webapp
npm install
npm run dev        # http://localhost:3000

# Backend (RAG)
cd rag
pip install -r requirements.txt
uvicorn main:app --reload  # http://127.0.0.1:8000
```

### Production

```bash
# Frontend build + start
npm run build
npm start              # Serves static assets

# Backend with production config
uvicorn main:app --host 0.0.0.0 --port 8000 --workers 4
```

### Environment Variables

#### Frontend (`.env.local`)

```
NEXT_PUBLIC_FIREBASE_API_KEY=...
NEXT_PUBLIC_FIREBASE_AUTH_DOMAIN=...
NEXT_PUBLIC_FIREBASE_PROJECT_ID=...
NEXT_PUBLIC_FIREBASE_STORAGE_BUCKET=...
NEXT_PUBLIC_FIREBASE_MESSAGING_SENDER_ID=...
NEXT_PUBLIC_FIREBASE_APP_ID=...
NEXT_PUBLIC_RAG_API_URL=http://127.0.0.1:8000
```

#### Backend (`rag/.env`)

```
GROQ_API_KEY=your_groq_key_here
```

---

## Security Considerations

- **Firebase Auth** handles email/password authentication with JWT tokens
- **Role-based access** — Users vs Lawyers have separate flows and data visibility
- **Firestore security rules** — Lawyers collection is read-only for regular users; lawyers can only write their own profiles
- **Input validation** — Yup schema on forms, Zod for API payloads
- **CORS** — Configured for frontend origin only in development
- **No secrets in client code** — Firebase config is public; actual keys in `.env.local`

---

## Future Architecture Directions

1. **Supabase Migration** — Replace Firebase Auth + Firestore with Supabase for unified backend
2. **pgvector** — Postgres vector extension for ChromaDB alternative with native SQL queries
3. **Vector Search Enhancement** — Multi-query re-ranking, cross-encoder reranking
4. **Multi-lingual Support** — Hindi/Tamil/Telugu embeddings + translation layer
5. **Document Upload** — User-uploaded PDFs → chunking → ChromaDB ingestion pipeline
6. **Real-time Notifications** — Firebase Cloud Messaging for lawyer replies / case updates