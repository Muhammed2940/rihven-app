<?php
declare(strict_types=1);

// P5 SOS: servisler ve sos:<acente>, sos_relay:<tag> kanalları (yalnız pg modunda).

use UmreApi\Auth\Ctx;
use UmreApi\Modules\Sos\SosBox;
use UmreApi\Modules\Sos\SosService;
use UmreApi\Services;

return static function (Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $s->register('sos.service', static fn(Services $s) => new SosService($s));
    $s->register('sos.box', static fn(Services $s) => new SosBox($s));
    // Personel (acente admini, aynı acentenin rehberi, genel yönetici). Sahibi kendi uyarısını user:<uid>'den izler.
    $s->rtChannel('sos', static fn(Ctx $c, string $id): bool => SosService::canWatch($c, $id));
    // Mesh posta kutusu: oturumu olan herkes (database.rules.json sos_relay okuma kuralı).
    $s->rtChannel('sos_relay', static fn(Ctx $c, string $id): bool => SosBox::validTag($id));
};
