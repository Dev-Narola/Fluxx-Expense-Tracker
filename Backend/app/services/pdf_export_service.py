import logging
from typing import List, Dict, Any
from reportlab.lib import colors
from reportlab.lib.pagesizes import letter, landscape
from reportlab.platypus import SimpleDocTemplate, Table, TableStyle, Paragraph, Spacer
from reportlab.lib.styles import getSampleStyleSheet

logger = logging.getLogger(__name__)

class PDFExportService:
    @staticmethod
    def generate(transactions: List[Dict], summary: Dict[str, Any], filepath: str, date_range: str = "") -> str:
        """
        Generate a PDF report for the given transactions.
        """
        logger.info(f"Generating PDF export at {filepath}")
        
        doc = SimpleDocTemplate(
            filepath,
            pagesize=landscape(letter),
            rightMargin=30,
            leftMargin=30,
            topMargin=30,
            bottomMargin=30
        )
        
        elements: List[Any] = []
        styles = getSampleStyleSheet()
        
        # Title
        title = Paragraph("<b>Flux Transactions Export</b>", styles['Title'])
        elements.append(title)
        
        if date_range:
            elements.append(Paragraph(f"Period: {date_range}", styles['Normal']))
            
        elements.append(Spacer(1, 20))
        
        # Summary Section
        summary_data = [
            ["Total Income", "Total Expenses", "Net Balance", "Transaction Count"],
            [
                summary.get("total_income", "-"),
                summary.get("total_expenses", "-"),
                summary.get("net_balance", "-"),
                str(summary.get("transaction_count", 0))
            ]
        ]
        
        summary_table = Table(summary_data, colWidths=[120, 120, 120, 120])
        summary_table.setStyle(TableStyle([
            ('BACKGROUND', (0, 0), (-1, 0), colors.HexColor("#EEEEEE")),
            ('TEXTCOLOR', (0, 0), (-1, 0), colors.black),
            ('ALIGN', (0, 0), (-1, -1), 'CENTER'),
            ('FONTNAME', (0, 0), (-1, 0), 'Helvetica-Bold'),
            ('FONTSIZE', (0, 0), (-1, 0), 12),
            ('BOTTOMPADDING', (0, 0), (-1, 0), 12),
            ('BACKGROUND', (0, 1), (-1, 1), colors.white),
            ('GRID', (0, 0), (-1, -1), 1, colors.black),
        ]))
        
        elements.append(summary_table)
        elements.append(Spacer(1, 30))
        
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
        
        table_data = [headers]
        for t in transactions:
            # Wrap description if it's too long
            desc = t.get("Description", "-")
            if len(desc) > 30:
                desc = desc[:27] + "..."
                
            table_data.append([
                t.get("Date", "-"),
                t.get("Merchant Name", "-"),
                desc,
                t.get("Category", "-"),
                t.get("Type", "-"),
                t.get("Amount", "-"),
                t.get("Payment Method", "-")
            ])
            
        col_widths = [70, 90, 150, 80, 60, 80, 100]
        tx_table = Table(table_data, colWidths=col_widths, repeatRows=1)
        
        tx_table.setStyle(TableStyle([
            ('BACKGROUND', (0, 0), (-1, 0), colors.HexColor("#D9D9D9")),
            ('TEXTCOLOR', (0, 0), (-1, 0), colors.black),
            ('ALIGN', (0, 0), (-1, -1), 'LEFT'),
            ('ALIGN', (5, 0), (5, -1), 'RIGHT'), # Amount column aligned right
            ('FONTNAME', (0, 0), (-1, 0), 'Helvetica-Bold'),
            ('FONTSIZE', (0, 0), (-1, 0), 10),
            ('BOTTOMPADDING', (0, 0), (-1, 0), 8),
            ('FONTSIZE', (0, 1), (-1, -1), 9),
            ('GRID', (0, 0), (-1, -1), 0.5, colors.grey),
            ('VALIGN', (0, 0), (-1, -1), 'MIDDLE'),
        ]))
        
        elements.append(tx_table)
        
        doc.build(elements)
        return filepath
