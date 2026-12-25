<?php
declare(strict_types=1);

// Temel gerçek zaman kanalları: user:, agency:, trip:. (Yalnız pg modunda.)

use UmreApi\Auth\Ctx;
use UmreApi\Services;

return static function (Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $s->rtChannel('user', static fn(Ctx $c, string $id): bool => $id === $c->uid);
    $s->rtChannel('agency', static fn(Ctx $c, string $id): bool => $c->isGlobal() || $c->agency === $id);
    $s->rtChannel('trip', static function (Ctx $c, string $id) use ($s): bool {
        $ag = $s->db()->value('SELECT agency_id FROM trips WHERE id = ?', [$id]);
        if ($ag === null) {
            return false;
        }
        if ($c->isGlobal()) {
            return true;
        }
        if ($c->agency !== $ag) {
            return false;
        }
        if ($c->isAgencyAdmin()) {
            return true;
        }
        if ($c->role === 'rehber') {
            return $s->policy()->tripOf($c, $id);
        }
        return in_array($id, [$c->user['mekke_seferi_id'] ?? null, $c->user['medine_seferi_id'] ?? null], true);
    });

};
