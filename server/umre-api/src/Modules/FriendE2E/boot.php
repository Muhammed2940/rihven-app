<?php
declare(strict_types=1);

// Arkadaş Takibi E2E posta kutusu (P4): servis, friend:<uid> (gelen kutusu, yalnız kendisi) ve
// friend_fix:<uid> (konum paketi: kendisi ya da uid -> ben bağı olan) kanalları.

use UmreApi\Auth\Ctx;
use UmreApi\Modules\FriendE2E\FriendService;
use UmreApi\Services;

return static function (Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $s->register('friend.service', static fn(Services $s) => new FriendService($s));
    $s->rtChannel('friend', static fn(Ctx $c, string $id): bool => $id === $c->uid);
    $s->rtChannel('friend_fix', static fn(Ctx $c, string $id): bool => $s->get('friend.service')->canWatchFix($c, $id));
};
