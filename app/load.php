<?php
// Burns CPU for a short time so the autoscaling behaviour can be tested.
// Usage: /load.php?ms=500   (1 to 2000 ms)

$ms  = min(max((int)($_GET['ms'] ?? 200), 1), 2000);
$end = microtime(true) + $ms / 1000;
$x   = 0;

while (microtime(true) < $end) {
    $x = crc32(md5((string)$x));
}

header('Content-Type: text/plain');
echo "burned {$ms}ms\n";
