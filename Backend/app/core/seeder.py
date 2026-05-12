from app.models.expense_category import ExpenseCategory

DEFAULT_CATEGORIES = [
    {"name": "Food", "icon": "restaurant", "color": "#EF4444"},
    {"name": "Transport", "icon": "directions_car", "color": "#3B82F6"},
    {"name": "Shopping", "icon": "shopping_cart", "color": "#F59E0B"},
    {"name": "Health", "icon": "medical_services", "color": "#10B981"},
    {"name": "Entertainment", "icon": "movie", "color": "#8B5CF6"},
    {"name": "Bills", "icon": "receipt", "color": "#6366F1"},
    {"name": "Education", "icon": "school", "color": "#EC4899"},
    {"name": "Other", "icon": "category", "color": "#6B7280"},
]

async def seed_default_categories():
    for cat_data in DEFAULT_CATEGORIES:
        # Check if global default category exists
        exists = await ExpenseCategory.find_one({
            "name": cat_data["name"],
            "is_default": True
        })
        
        if not exists:
            category = ExpenseCategory(
                user_id=None,
                name=cat_data["name"],
                icon=cat_data["icon"],
                color=cat_data["color"],
                is_default=True
            )
            await category.insert()
