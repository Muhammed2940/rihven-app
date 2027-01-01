<?php
declare(strict_types=1);

// P3 kontrol merkezi: risk, merkez↔acente mesajları, şikâyetler, silme talepleri, denetim, analiz, personel.
// Sözleşme: API_SOZLESME.md §7.5.

use UmreApi\Http\Json;
use UmreApi\Http\Router;
use UmreApi\Modules\ControlCenter\ControlCenterService;
use UmreApi\Request;
use UmreApi\Services;

return static function (Router $r, Services $s): void {
    if (!$s->pgMode()) {
        return;
    }
    $svc = static fn(): ControlCenterService => $s->get('controlcenter.service');
    $auth = static fn(Request $q, ?int $age = null) => $s->auth()->authenticate($q, $age);
    $ok = static fn(array $x = []) => Json::ok(['ok' => true] + $x);

    $r->get('/v1/admin/risk-reviews', static fn(Request $q) => Json::ok(['items' => $svc()->riskReviews($auth($q))]));
    $r->put('/v1/admin/risk-reviews/{id}', static fn(Request $q, array $p) => Json::ok(['review' => $svc()->saveRiskReview($auth($q), $p['id'], Json::body($q))]));

    $r->get('/v1/agency-messages', static fn(Request $q) => Json::ok(['items' => $svc()->messages($auth($q), $q)]));
    $r->post('/v1/agency-messages', static fn(Request $q) => Json::ok(['message' => $svc()->sendMessage($auth($q), Json::body($q))], 201));
    $r->post('/v1/agency-messages/broadcast', static fn(Request $q) => Json::ok($svc()->broadcast($auth($q), Json::body($q)), 201));
    $r->post('/v1/agency-messages/read', static fn(Request $q) => $ok(['updated' => $svc()->markRead($auth($q), Json::body($q))]));
    $r->delete('/v1/agency-messages/{id}', static function (Request $q, array $p) use ($svc, $auth, $ok) {
        $svc()->deleteMessage($auth($q), $p['id']);
        return $ok();
    });

    $r->get('/v1/admin/reports', static fn(Request $q) => Json::ok(['items' => $svc()->reports($auth($q), $q)]));
    $r->delete('/v1/admin/reports', static function (Request $q) use ($svc, $auth, $ok) {
        $t = $q->query['target_id'] ?? '';
        if (!is_string($t) || $t === '' || strlen($t) > 128) {
            throw new \UmreApi\ApiException(400, 'invalid_request', 'target_id gerekli.');
        }
        return $ok(['deleted' => $svc()->deleteReports($auth($q), null, $t)]);
    });
    $r->delete('/v1/admin/reports/{id}', static fn(Request $q, array $p) => $ok(['deleted' => $svc()->deleteReports($auth($q), $p['id'], null)]));

    $r->get('/v1/me/deletion-request', static fn(Request $q) => Json::ok(['request' => $svc()->myDeletionRequest($auth($q))]));
    $r->post('/v1/me/deletion-request', static fn(Request $q) => Json::ok(['request' => $svc()->requestDeletion($auth($q))], 201), ['body' => 'any']);
    $r->delete('/v1/me/deletion-request', static function (Request $q) use ($svc, $auth, $ok) {
        $svc()->withdrawDeletion($auth($q));
        return $ok();
    });
    $r->get('/v1/admin/deletion-requests', static fn(Request $q) => Json::ok(['items' => $svc()->deletionRequests($auth($q))]));
    $r->delete('/v1/admin/deletion-requests/{uid}', static function (Request $q, array $p) use ($svc, $auth, $ok) {
        $svc()->closeDeletion($auth($q), $p['uid']);
        return $ok();
    });

    $r->get('/v1/admin/audit-logs', static fn(Request $q) => Json::ok(['items' => $svc()->auditLogs($auth($q), $q)]));
    $r->post('/v1/admin/audit-logs', static function (Request $q) use ($svc, $auth, $ok) {
        $svc()->writeAudit($auth($q), Json::body($q));
        return $ok();
    });
    $r->get('/v1/admin/analytics/summary', static fn(Request $q) => Json::ok($svc()->analytics($auth($q), $q)));

    $lead = static fn(): \UmreApi\Modules\ControlCenter\LeadAdmin => $s->get('controlcenter.leads');
    $r->get('/v1/admin/leads', static fn(Request $q) => Json::ok(['items' => $lead()->list($auth($q), $q)]));
    $r->get('/v1/admin/leads/{id}', static fn(Request $q, array $p) => Json::ok(['lead' => $lead()->get($auth($q), $p['id'])]));
    $r->patch('/v1/admin/leads/{id}', static fn(Request $q, array $p) => Json::ok(['lead' => $lead()->patch($auth($q), $p['id'], Json::body($q))]));
    $r->post('/v1/admin/leads/{id}/olaylar', static function (Request $q, array $p) use ($lead, $auth, $ok) {
        $lead()->addEvent($auth($q), $p['id'], Json::body($q));
        return $ok();
    });
    $r->delete('/v1/admin/leads/{id}', static function (Request $q, array $p) use ($lead, $auth, $ok) {
        $lead()->delete($auth($q), $p['id']);
        return $ok();
    });
    $r->get('/v1/admin/email-outbox', static fn(Request $q) => Json::ok(['items' => $lead()->outbox($auth($q), $q)]));
    $r->post('/v1/admin/email-outbox', static fn(Request $q) => Json::ok($lead()->enqueue($auth($q), Json::body($q)), 201));

    $r->post('/v1/admin/email-outbox/{id}/retry', static fn(Request $q, array $p) => Json::ok($lead()->retry($auth($q), $p['id'])), ['body' => 'any']);

    $r->get('/v1/admin/staff', static fn(Request $q) => Json::ok(['items' => $svc()->staff($auth($q))]));
    $r->patch('/v1/admin/staff/{uid}', static fn(Request $q, array $p) => Json::ok($svc()->changeStaffRole($auth($q, 900), $p['uid'], Json::body($q))));
    $r->get('/v1/admin/staff/{uid}/changes', static fn(Request $q, array $p) => Json::ok(['items' => $svc()->staffChanges($auth($q), $p['uid'])]));
};
