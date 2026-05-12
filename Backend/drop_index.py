import asyncio
import os
from motor.motor_asyncio import AsyncIOMotorClient

async def main():
    try:
        url = 'mongodb+srv://Flux:Flux%40201204@main.a35cqtx.mongodb.net/?appName=Main'
        client = AsyncIOMotorClient(url)
        db = client.get_database('flux_db')
        await db.wallet.drop_index('user_id_1')
        print('Index dropped successfully from "wallet" collection!')
    except Exception as e:
        print('Error dropping index:', e)

asyncio.run(main())
