from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from app.core.config import settings
from app.api.routes import router as api_router

app = FastAPI(
    title=settings.PROJECT_NAME,
    version=settings.PROJECT_VERSION,
    description="API Backend for AI To-Do List powered by LangGraph & Supabase"
)

# Setup CORS (Penting untuk akses dari Flutter Web / Mobile)
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"], # Mengizinkan semua origin (aman untuk dev mode)
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(api_router, prefix="/api/v1")

@app.get("/")
async def root():
    return {"message": "AI To-Do List Backend is Running", "status": "ok"}

@app.get("/health")
async def health_check():
    return {"status": "healthy"}
