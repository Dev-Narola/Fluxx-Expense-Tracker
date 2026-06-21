import logging
from typing import List, Dict, Any
from openpyxl import Workbook
from openpyxl.styles import Font, Alignment, PatternFill
from openpyxl.utils import get_column_letter

logger = logging.getLogger(__name__)

class ExcelExportService:
    @staticmethod
    def generate(transactions: List[Dict], summary: Dict[str, Any], filepath: str) -> str:
        """
        Generate an Excel file (.xlsx) for the given transactions.
        """
        logger.info(f"Generating Excel export at {filepath}")
        
        wb = Workbook()
        ws = wb.active
        assert ws is not None
        ws.title = "Transactions Report"
        
        # Summary Section
        summary_headers = ["Total Income", "Total Expenses", "Net Balance", "Transaction Count"]
        ws.append(["Summary Report"])
        ws.merge_cells('A1:D1')
        ws['A1'].font = Font(bold=True, size=14)
        
        ws.append(summary_headers)
        for col in range(1, 5):
            cell = ws.cell(row=2, column=col)
            cell.font = Font(bold=True)
            cell.fill = PatternFill(start_color="EEEEEE", end_color="EEEEEE", fill_type="solid")
            
        ws.append([
            summary.get("total_income", "-"),
            summary.get("total_expenses", "-"),
            summary.get("net_balance", "-"),
            str(summary.get("transaction_count", 0))
        ])
        
        ws.append([]) # Empty row
        
        # Transactions Table
        headers = [
            "Date",
            "Merchant Name",
            "Description",
            "Category",
            "Type",
            "Amount",
            "Payment Method"
        ]
        
        ws.append(headers)
        header_row = 5
        for col in range(1, len(headers) + 1):
            cell = ws.cell(row=header_row, column=col)
            cell.font = Font(bold=True)
            cell.fill = PatternFill(start_color="D9D9D9", end_color="D9D9D9", fill_type="solid")
            
        # Freeze panes at the header
        ws.freeze_panes = ws[f'A{header_row + 1}']
        
        # Data
        for row_idx, t in enumerate(transactions, start=header_row + 1):
            ws.append([
                t.get("Date", "-"),
                t.get("Merchant Name", "-"),
                t.get("Description", "-"),
                t.get("Category", "-"),
                t.get("Type", "-"),
                t.get("Amount", "-"),
                t.get("Payment Method", "-")
            ])
            
        # Auto-size columns
        for col_idx, col in enumerate(ws.columns, 1):
            max_length = 0
            column_letter = get_column_letter(col_idx)
            for cell in col:
                try:
                    if cell.value and len(str(cell.value)) > max_length:
                        max_length = len(str(cell.value))
                except:
                    pass
            adjusted_width = (max_length + 2)
            ws.column_dimensions[column_letter].width = min(adjusted_width, 50) # Cap at 50

        wb.save(filepath)
        return filepath
