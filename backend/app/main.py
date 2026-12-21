from pathlib import Path

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import FileResponse
from fastapi.staticfiles import StaticFiles

from . import models
from .database import engine
from .routes import preguntas
from .checkpoints import router as checkpoint_router
from .perfil import router as perfil_router
from .acceso import router as acceso_router
from .tutor import router as tutor_router
from .escritas import router as escritas_router
from .docencia import router as docencia_router
from .reportes import router as reportes_router
from .ranking import router as ranking_router

models.Base.metadata.create_all(bind=engine)

app = FastAPI(title="Quiz Adventure API")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(preguntas.router)
app.include_router(acceso_router)
app.include_router(perfil_router)
app.include_router(checkpoint_router)
app.include_router(tutor_router)
app.include_router(escritas_router)
app.include_router(docencia_router)
app.include_router(reportes_router)
app.include_router(ranking_router)

STATIC_DIR = Path(__file__).parent / "static"
app.mount("/static", StaticFiles(directory=STATIC_DIR), name="static")


@app.get("/")
def root():
    return {"status": "ok", "servicio": "Quiz Adventure API"}


@app.get("/admin")
def admin_panel():
    return FileResponse(STATIC_DIR / "admin.html")
