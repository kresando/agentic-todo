import os
from pydantic_settings import BaseSettings, SettingsConfigDict

class Settings(BaseSettings):
    PROJECT_NAME: str = "AI To-Do List"
    PROJECT_VERSION: str = "0.1.0"
    
    # Supabase
    SUPABASE_URL: str
    SUPABASE_KEY: str
    
    # LLM Configuration (Qwen / OpenAI / Others)
    # Jika pakai Qwen via DashScope/Alibaba: set BASE_URL dan API KEY sesuai provider
    # Jika pakai Qwen via Ollama: set BASE_URL="http://localhost:11434/v1" dan API_KEY="ollama"
    LLM_API_KEY: str  # Diisi API Key provider (atau 'ollama' jika lokal)
    LLM_MODEL: str = "qwen-plus" # Contoh model name. Bisa 'qwen2.5:7b' (Ollama) atau 'qwen-plus' (Alibaba)
    LLM_BASE_URL: str | None = "https://dashscope-intl.aliyuncs.com/compatible-mode/v1" # Default Alibaba Cloud Endpoint
    
    # LangSmith (Optional for tracing)
    LANGCHAIN_TRACING_V2: str = "false"
    LANGCHAIN_API_KEY: str | None = None

    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        case_sensitive=True,
        extra="ignore" 
    )

settings = Settings()
