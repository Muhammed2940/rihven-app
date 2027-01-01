<?php
declare(strict_types=1);

// fs_export.php ve fs_kapsam.php ortak parçası: Firebase okuma nesnesi. Storage listelemek için ek
// salt-okunur kapsam yalnız burada istenir (web isteklerinin jeton kapsamı değişmez).

use UmreApi\Config;
use UmreApi\GoogleAccessToken;
use UmreApi\Migration\FirebaseKaynak;

if (PHP_SAPI !== 'cli') {
    exit;
}

/** @param array{cfg:array<string,mixed>,parts:array<string,mixed>} $boot */
function umre_firebase_kaynak(array $boot): FirebaseKaynak
{
    $cfg = $boot['cfg'];
    $p = $boot['parts'];
    $tokens = new GoogleAccessToken($p['sa'], $p['http'], $p['cache'], $p['clock'], [
        ...Config::DEFAULT_SCOPES,
        'https://www.googleapis.com/auth/devstorage.read_only',
    ]);
    $project = (string)$cfg['project_id'];
    return new FirebaseKaynak(
        (string)$cfg['firestore_base'],
        (string)$cfg['identity_base'],
        (string)($cfg['rtdb_base'] ?? ('https://' . $project . '-default-rtdb.firebaseio.com')),
        $project,
        $tokens,
        $p['http']
    );
}
