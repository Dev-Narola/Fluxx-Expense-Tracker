import os
import asyncio
from motor.motor_asyncio import AsyncIOMotorClient
from dotenv import load_dotenv

async def check():
    load_dotenv('Backend/.env')
    uri = os.getenv('MONGODB_URI')
    print("Testing MONGODB_URI from Backend/.env")
    try:
        client = AsyncIOMotorClient(uri)
        await client.admin.command('ping')
        print("MongoDB Ping Successful")
    except Exception as e:
        print(f"MongoDB Connection Failed: {e}")

if __name__ == "__main__":
    asyncio.run(check())
