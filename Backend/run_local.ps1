Write-Output "Setting up Flux Backend locally..."

# Install dependencies
# pip install -r requirements.txt

# Start Redis (make sure Redis is installed & in PATH)
Write-Output "Starting Redis server..."
Start-Process redis-server

Start-Sleep -Seconds 2

# Start FastAPI
Write-Output "Starting FastAPI server..."
Start-Process uvicorn -ArgumentList "app.main:app --reload --host 0.0.0.0 --port 8000"

# Start Celery worker
Write-Output "Starting Celery worker..."
Start-Process celery -ArgumentList "-A app.tasks.worker worker --loglevel=info"

# Start Celery beat
Write-Output "Starting Celery beat..."
Start-Process celery -ArgumentList "-A app.tasks.worker beat --loglevel=info"

Write-Output "All services started. Access API at http://localhost:8000"