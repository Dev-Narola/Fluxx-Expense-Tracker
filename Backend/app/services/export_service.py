import os
import uuid
import logging
from typing import List, Dict, Any, Tuple
from datetime import datetime, date

from app.models.expense import Expense
from app.models.income_entry import IncomeEntry
from app.models.expense_category import ExpenseCategory
from app.models.user import User

from app.services.csv_export_service import CSVExportService
from app.services.excel_export_service import ExcelExportService
from app.services.pdf_export_service import PDFExportService

logger = logging.getLogger(__name__)


class ExportService:
    @staticmethod
    async def get_export_data(
        user: User,
        start_date: date,
        end_date: date,
        filter_type: str
    ) -> Tuple[List[Dict[str, Any]], Dict[str, Any]]:
        """
        Fetch, format, and sort transactions within the given date range.
        Returns a tuple of (formatted_transactions_list, summary_dict).
        """
        # Convert dates to datetime with min/max times for query
        start_dt = datetime.combine(start_date, datetime.min.time())
        end_dt = datetime.combine(end_date, datetime.max.time())
        
        transactions = []
        total_income = 0.0
        total_expenses = 0.0
        
        # Format currency based on user preferences or default to Rupee/Dollar
        currency_symbol = "₹" # Based on the existing examples
        
        # Fetch Expenses
        if filter_type in ["expense", "both"]:
            expenses = await Expense.find(
                Expense.user_id == user.id,
                Expense.is_deleted == False,
                Expense.date >= start_dt,
                Expense.date <= end_dt
            ).to_list()
            
            # Cache category lookups to avoid n+1 queries
            category_cache = {}
            for e in expenses:
                cat_name = "Uncategorized"
                if e.category_id:
                    cat_id_str = str(e.category_id)
                    if cat_id_str not in category_cache:
                        cat = await ExpenseCategory.get(e.category_id)
                        category_cache[cat_id_str] = cat.name if cat else "Unknown"
                    cat_name = category_cache[cat_id_str]
                
                # Payment method formatting
                payment_method = e.payment_method.value.title() if hasattr(e.payment_method, 'value') else str(e.payment_method).title()
                
                transactions.append({
                    "Date": e.date.strftime("%d %b %Y"),
                    "Merchant Name": e.title,
                    "Description": e.note or "-",
                    "Category": cat_name,
                    "Type": "Expense",
                    "Amount": f"{currency_symbol}{e.amount:,.2f}",
                    "Payment Method": payment_method,
                    "_raw_date": e.date,
                    "_raw_amount": e.amount
                })
                total_expenses += e.amount

        # Fetch Income
        if filter_type in ["income", "both"]:
            incomes = await IncomeEntry.find(
                IncomeEntry.user_id == user.id,
                IncomeEntry.date >= start_dt,
                IncomeEntry.date <= end_dt
            ).to_list()
            
            for i in incomes:
                source = i.source.value.title() if hasattr(i.source, 'value') else str(i.source).title()
                transactions.append({
                    "Date": i.date.strftime("%d %b %Y"),
                    "Merchant Name": i.title,
                    "Description": i.note or "-",
                    "Category": source,
                    "Type": "Income",
                    "Amount": f"{currency_symbol}{i.amount:,.2f}",
                    "Payment Method": i.transaction_type.title() if i.transaction_type else "Cash",
                    "_raw_date": i.date,
                    "_raw_amount": i.amount
                })
                total_income += i.amount
                
        # Sort by date descending (newest first)
        transactions.sort(key=lambda x: x["_raw_date"], reverse=True)
        
        # Remove internal sorting fields
        for t in transactions:
            t.pop("_raw_date", None)
            t.pop("_raw_amount", None)
            
        summary = {
            "total_income": f"{currency_symbol}{total_income:,.2f}",
            "total_expenses": f"{currency_symbol}{total_expenses:,.2f}",
            "net_balance": f"{currency_symbol}{(total_income - total_expenses):,.2f}",
            "transaction_count": len(transactions)
        }
        
        return transactions, summary

    @staticmethod
    async def generate_export_file(
        user: User,
        start_date: date,
        end_date: date,
        format_type: str,
        filter_type: str,
        job_id: str
    ) -> str:
        """
        Generates the export file in the requested format and returns the file path.
        """
        transactions, summary = await ExportService.get_export_data(user, start_date, end_date, filter_type)
        
        # Ensure uploads directory exists
        os.makedirs("uploads/exports", exist_ok=True)
        
        filename = f"transactions_{start_date.strftime('%Y-%m-%d')}_to_{end_date.strftime('%Y-%m-%d')}_{job_id}"
        filepath = f"uploads/exports/{filename}"
        
        if format_type == "csv":
            filepath += ".csv"
            return CSVExportService.generate(transactions, filepath)
        elif format_type == "excel":
            filepath += ".xlsx"
            return ExcelExportService.generate(transactions, summary, filepath)
        elif format_type == "pdf":
            filepath += ".pdf"
            date_range_str = f"{start_date.strftime('%d %b %Y')} - {end_date.strftime('%d %b %Y')}"
            return PDFExportService.generate(transactions, summary, filepath, date_range=date_range_str)
        else:
            raise ValueError(f"Unsupported format: {format_type}")
