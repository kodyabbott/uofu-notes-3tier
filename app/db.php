<?php
// Shared helpers for the notes app.

function db(): mysqli {
    $cfg = parse_ini_file('/etc/notes/config.ini', true);
    if ($cfg === false || !isset($cfg['db'])) {
        throw new RuntimeException('config missing');
    }
    $c = $cfg['db'];

    mysqli_report(MYSQLI_REPORT_ERROR | MYSQLI_REPORT_STRICT);
    $m = mysqli_init();
    $m->options(MYSQLI_OPT_CONNECT_TIMEOUT, 3);
    $m->real_connect($c['host'], $c['user'], $c['password'], $c['name']);
    return $m;
}

// Reads a value from the EC2 instance metadata service (IMDSv2).
function instance_id(): string {
    $put = stream_context_create(['http' => [
        'method'  => 'PUT',
        'header'  => "X-aws-ec2-metadata-token-ttl-seconds: 60\r\nContent-Length: 0\r\n",
        'content' => '',
        'timeout' => 1,
    ]]);
    $token = @file_get_contents('http://169.254.169.254/latest/api/token', false, $put);
    if ($token === false) {
        return 'unknown';
    }

    $get = stream_context_create(['http' => [
        'method'  => 'GET',
        'header'  => "X-aws-ec2-metadata-token: $token\r\n",
        'timeout' => 1,
    ]]);
    $id = @file_get_contents('http://169.254.169.254/latest/meta-data/instance-id', false, $get);
    return $id === false ? 'unknown' : $id;
}

function h(string $s): string {
    return htmlspecialchars($s, ENT_QUOTES, 'UTF-8');
}
