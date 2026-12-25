<?php
declare(strict_types=1);

// P2 içerik kanalı: content:<belge> (cuma, canli, prayer_times, paketler, ...). İçerik herkese
// açık (ya da oturumlu herkese) olduğundan oturumlu her kullanıcı dinleyebilir.

use UmreApi\Auth\Ctx;
use UmreApi\Services;

return static function (Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $s->rtChannel('content', static fn(Ctx $c, string $id): bool => preg_match('/^[a-z0-9_-]{1,60}$/D', $id) === 1);
};
