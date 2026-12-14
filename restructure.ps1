$NEETHI = "C:\Users\ssour\OneDrive\Desktop\NEETHI"

# Remove frontend dir if exists
if (Test-Path "$NEETHI\frontend") { Remove-Item -Path "$NEETHI\frontend" -Recurse -Force }

# Create frontend directory and move app into it
mkdir "$NEETHI\frontend"
Move-Item -Path "$NEETHI\app" -Destination "$NEETHI\frontend\app"

# Create backend directory and move rag into it
mkdir "$NEETHI\backend"
Move-Item -Path "$NEETHI\rag" -Destination "$NEETHI\backend"

# Create docs directory and move documentation
mkdir "$NEETHI\docs"
Move-Item -Path "$NEETHI\rag-architecture.md" -Destination "$NEETHI\docs\rag-architecture.md" -Force
Move-Item -Path "$NEETHI\system-architecture.md" -Destination "$NEETHI\docs\system-architecture.md" -Force

Write-Host "Restructuring complete!"
Write-Host "Frontend items: " (Get-ChildItem -Path "$NEETHI\frontend" -Name)
Write-Host "Backend items: " (Get-ChildItem -Path "$NEETHI\backend" -Name)
Write-Host "Docs items: " (Get-ChildItem -Path "$NEETHI\docs" -Name)