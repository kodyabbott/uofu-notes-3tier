<?php
require __DIR__ . '/db.php';

header('Content-Type: application/json');

try {
    $m = db();
    $m->query('SELECT 1');
    http_response_code(200);
    echo json_encode(['status' => 'ok', 'instance' => instance_id()]);
} catch (Throwable $e) {
    http_response_code(503);
    echo json_encode(['status' => 'db_unreachable', 'instance' => instance_id()]);
}
