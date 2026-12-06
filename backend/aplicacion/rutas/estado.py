from fastapi import APIRouter

router = APIRouter(tags=["salud"])


@router.get("/health")
def estado_del_servicio() -> dict[str, str]:
    return {"status": "ok"}
