"""
Runtime ad config served to mobile clients.

The mobile AdsService calls ``GET /v1/config/ads`` on launch to learn:
  * whether ads are enabled right now (kill-switch for staged rollouts);
  * the per-platform ad-unit IDs to use for each format.

In dev we ship Google's official *sample* IDs (clickable, never
monetising) so engineers can verify the integration without leaking test
traffic into a real AdMob account. Production values come from
environment variables — see ``.env.example`` and ``render.yaml``.

App-level IDs (the ``ca-app-pub-…~…`` form) are NOT here; they live in
the mobile manifests and are wired by Gradle at build time.
"""
from fastapi import APIRouter
from typing import Dict, Any

from app.core.config import settings

router = APIRouter(prefix="/v1/config", tags=["config"])


# Google's officially published test IDs. Safe to embed because they
# never produce real impressions / revenue — they always show a
# placeholder creative.
_FALLBACK_ANDROID_BANNER = "ca-app-pub-3940256099942544/6300978111"
_FALLBACK_IOS_BANNER = "ca-app-pub-3940256099942544/2934735716"
_FALLBACK_ANDROID_INTERSTITIAL = "ca-app-pub-3940256099942544/1033173712"
_FALLBACK_IOS_INTERSTITIAL = "ca-app-pub-3940256099942544/4411468910"
_FALLBACK_ANDROID_REWARDED = "ca-app-pub-3940256099942544/5224354917"
_FALLBACK_IOS_REWARDED = "ca-app-pub-3940256099942544/1712485313"


@router.get("/ads")
async def get_ads_config() -> Dict[str, Any]:
    """
    Return the active ad config to the mobile client.

    * ``show_ads`` — global kill-switch. If false, the client never asks
      AdMob for an ad and never shows one.
    * ``*_id`` fields default to Google's sample IDs when not configured,
      so the integration test path is always exercise-able in dev.
    """
    return {
        "show_ads": bool(settings.ADS_ENABLED),
        "android_banner_id": settings.ADMOB_ANDROID_BANNER_ID or _FALLBACK_ANDROID_BANNER,
        "android_interstitial_id": (
            settings.ADMOB_ANDROID_INTERSTITIAL_ID or _FALLBACK_ANDROID_INTERSTITIAL
        ),
        "android_rewarded_id": settings.ADMOB_ANDROID_REWARDED_ID or _FALLBACK_ANDROID_REWARDED,
        "ios_banner_id": settings.ADMOB_IOS_BANNER_ID or _FALLBACK_IOS_BANNER,
        "ios_interstitial_id": (
            settings.ADMOB_IOS_INTERSTITIAL_ID or _FALLBACK_IOS_INTERSTITIAL
        ),
        "ios_rewarded_id": settings.ADMOB_IOS_REWARDED_ID or _FALLBACK_IOS_REWARDED,
    }
