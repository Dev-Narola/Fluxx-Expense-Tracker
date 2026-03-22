"""Analytics router — overview, categories, trends, daily, budget."""
from fastapi import APIRouter

router = APIRouter()


@router.get("/overview")
async def analytics_overview():
    """Totals for date range (spent, income, net)."""
    pass


@router.get("/by-category")
async def by_category():
    """Spend grouped by category."""
    pass


@router.get("/trends")
async def trends():
    """Monthly comparison last 6 months."""
    pass


@router.get("/daily")
async def daily_analytics():
    """Day-by-day spend for date range."""
    pass


@router.get("/budget-status")
async def budget_status():
    """Budget vs actual per category."""
    pass
