<#
.SYNOPSIS
  Spin up Redis, the FastAPI web process, a Celery worker, and a Celery beat
  scheduler locally.

.DESCRIPTION
  Designed for local dev only. Production deploys use render.yaml.

  * The Celery entry point is app.celery_worker.celery_app (initialised in
    app/celery_worker.py), not the old empty app.tasks module.
  * Set EXPORT_USE_CELERY=true in the environment if you want export jobs
    to land on the worker (recommended).
#>

$ErrorActionPreference = 'Stop'

Write-Host "Setting up Flux Backend locally..."

# ── 1. Redis ───────────────────────────────────────────────────────────
if (-not (Get-Process -Name redis-server -ErrorAction SilentlyContinue)) {
    Write-Host "Starting Redis server..."
    Start-Process -FilePath "redis-server" -PassThru | Out-Null
    Start-Sleep -Seconds 2
} else {
    Write-Host "Redis already running."
}

# ── 2. FastAPI web process ─────────────────────────────────────────────
Write-Host "Starting FastAPI server..."
$uvicornArgs = @(
    'app.main:app',
    '--reload',
    '--host', '0.0.0.0',
    '--port', '8000'
)
Start-Process -FilePath "uvicorn" -ArgumentList $uvicornArgs -PassThru | Out-Null

# ── 3. Celery worker ───────────────────────────────────────────────────
Write-Host "Starting Celery worker..."
$workerArgs = @(
    '-A', 'app.celery_worker.celery_app',
    'worker',
    '--loglevel=info',
    '--pool=prefork',
    '--concurrency=2'
)
Start-Process -FilePath "celery" -ArgumentList $workerArgs -PassThru | Out-Null

# ── 4. Celery beat (for periodic tasks) ────────────────────────────────
Write-Host "Starting Celery beat..."
$beatArgs = @(
    '-A', 'app.celery_worker.celery_app',
    'beat',
    '--loglevel=info'
)
Start-Process -FilePath "celery" -ArgumentList $beatArgs -PassThru | Out-Null

Write-Host ""
Write-Host "All services started. Open http://localhost:8000/docs for Swagger UI."
Write-Host "Inspect Celery with: celery -A app.celery_worker.celery_app flower"