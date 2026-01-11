<# 
Ollama + Open WebUI on Docker Desktop (Windows) + AUTO MODEL PULL
- Creates: C:\Docker\ollama-webui
- Starts: ollama + open-webui
- Pulls models via: docker exec ollama ollama pull <model>
#>

$ErrorActionPreference = "Continue"

# ---- Settings ----
$BasePath = "C:\Docker\ollama-webui"
$ComposePath = Join-Path $BasePath "docker-compose.yml"

# Choose what models to auto-pull (edit this list if you want)
# Common picks:
# - llama3.2 (general chat)
# - mistral (fast + good)
# - qwen2.5 (strong general)
# - nomic-embed-text (embeddings for RAG/search in some setups)
$Models = @(
  "llama3.2",
  "mistral",
  "qwen2.5",
  "nomic-embed-text"
)

# ---- Checks ----
if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
  Write-Host "❌ Docker CLI not found. Install Docker Desktop and try again."
  return
}

try { docker info | Out-Null } catch {
  Write-Host "❌ Docker doesn't seem to be running. Start Docker Desktop and retry."
  return
}

# ---- Create folder ----
New-Item -ItemType Directory -Path $BasePath -Force | Out-Null

# ---- Write docker-compose.yml ----
$compose = @"
services:
  ollama:
    image: ollama/ollama:latest
    container_name: ollama
    restart: unless-stopped
    ports:
      - "11434:11434"
    volumes:
      - ollama:/root/.ollama

  open-webui:
    image: ghcr.io/open-webui/open-webui:main
    container_name: open-webui
    restart: unless-stopped
    depends_on:
      - ollama
    ports:
      - "3000:8080"
    environment:
      - OLLAMA_BASE_URL=http://ollama:11434
    volumes:
      - openwebui:/app/backend/data

volumes:
  ollama:
  openwebui:
"@

Set-Content -Path $ComposePath -Value $compose -Encoding UTF8

# ---- Start stack ----
Push-Location $BasePath
docker compose up -d 2>&1 | Out-Host
Pop-Location

# ---- Wait for Ollama container to be running ----
Write-Host ""
Write-Host "⏳ Waiting for Ollama container to be ready..."

$maxWaitSeconds = 60
$start = Get-Date
do {
  $status = (docker inspect -f '{{.State.Status}}' ollama 2>$null)
  if ($status -eq "running") { break }
  Start-Sleep -Seconds 2
} while ((Get-Date) - $start -lt [TimeSpan]::FromSeconds($maxWaitSeconds))

if ($status -ne "running") {
  Write-Host "❌ Ollama container is not running yet. Check: docker ps"
  Write-Host "   Logs: docker logs ollama"
  return
}

Write-Host "✅ Ollama is running."

# ---- Pull models ----
Write-Host ""
Write-Host "📦 Pulling models (this can take a while depending on model size + internet)..."

foreach ($m in $Models) {
  if ([string]::IsNullOrWhiteSpace($m)) { continue }
  Write-Host ""
  Write-Host "➡️  Pulling: $m"
  docker exec -it ollama ollama pull $m 2>&1 | Out-Host
}

# ---- Done ----
Write-Host ""
Write-Host "✅ Setup complete."
Write-Host "🌐 Open WebUI: http://localhost:3000"
Write-Host "🧠 Ollama API: http://localhost:11434"
Write-Host ""
Write-Host "🛑 To stop later:"
Write-Host "   cd $BasePath"
Write-Host "   docker compose down"
Write-Host ""
