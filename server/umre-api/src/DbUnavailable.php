<?php
declare(strict_types=1);

namespace UmreApi;

/** Veritabanına ulaşılamıyor (bağlantı/eklenti). İstemciye 503 db_unavailable döner. */
final class DbUnavailable extends \RuntimeException
{
}
