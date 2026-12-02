import json
import logging
import time
from typing import Any, Dict, Optional, Tuple

from app.core.config import get_settings

logger = logging.getLogger("fitlife.cache")


class CacheService:
    """Redis-backed cache with automatic in-process TTL fallback when Redis is unavailable."""

    def __init__(self) -> None:
        self._memory: Dict[str, Tuple[float, str]] = {}
        self._redis = None
        self._redis_checked = False

    def _get_redis(self):
        if self._redis_checked:
            return self._redis
        self._redis_checked = True
        try:
            import redis

            settings = get_settings()
            client = redis.Redis.from_url(settings.REDIS_URL, socket_connect_timeout=0.5, decode_responses=True)
            client.ping()
            self._redis = client
            logger.info("Connected to Redis cache")
        except Exception:
            self._redis = None
            logger.info("Redis unavailable locally; using in-memory cache fallback")
        return self._redis

    def get_json(self, key: str) -> Optional[Any]:
        client = self._get_redis()
        if client is not None:
            try:
                raw = client.get(key)
                return json.loads(raw) if raw else None
            except Exception:
                pass
        entry = self._memory.get(key)
        if not entry:
            return None
        expires_at, raw = entry
        if time.time() > expires_at:
            self._memory.pop(key, None)
            return None
        return json.loads(raw)

    def set_json(self, key: str, value: Any, ttl_seconds: int = 300) -> None:
        raw = json.dumps(value, default=str)
        client = self._get_redis()
        if client is not None:
            try:
                client.setex(key, ttl_seconds, raw)
                return
            except Exception:
                pass
        self._memory[key] = (time.time() + ttl_seconds, raw)

    def delete(self, key: str) -> None:
        client = self._get_redis()
        if client is not None:
            try:
                client.delete(key)
            except Exception:
                pass
        self._memory.pop(key, None)


cache_service = CacheService()
