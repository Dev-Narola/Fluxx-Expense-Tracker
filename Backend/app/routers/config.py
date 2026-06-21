from fastapi import APIRouter
from typing import Dict, Any

router = APIRouter(prefix="/v1/config", tags=["config"])

@router.get("/ads")
async def get_ads_config() -> Dict[str, Any]:
    return {
        "show_ads": True,
        # iOS Banner ID
        "ios_banner_id": "ca-app-pub-3940256099942544/2934735716",
        # Android Banner ID
        "android_banner_id": "ca-app-pub-3940256099942544/6300978111"
    }
