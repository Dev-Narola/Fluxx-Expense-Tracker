import csv
from typing import List, Dict
import logging

logger = logging.getLogger(__name__)

class CSVExportService:
    @staticmethod
    def generate(transactions: List[Dict], filepath: str) -> str:
        """
        Generate a CSV file for the given transactions.
        transactions is expected to be a list of dictionaries with keys matching the required columns.
        """
        logger.info(f"Generating CSV export at {filepath} with {len(transactions)} transactions.")
        
        headers = [
            "Date",
            "Merchant Name",
            "Description",
            "Category",
            "Type",
            "Amount",
            "Payment Method"
        ]
        
        with open(filepath, mode="w", newline="", encoding="utf-8") as f:
            writer = csv.DictWriter(f, fieldnames=headers)
            writer.writeheader()
            for t in transactions:
                writer.writerow(t)
                
        return filepath
