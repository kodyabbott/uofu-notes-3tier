<?php
require __DIR__ . '/db.php';

$error = null;
$notes = [];

try {
    $m = db();

    if ($_SERVER['REQUEST_METHOD'] === 'POST') {
        $body = trim($_POST['body'] ?? '');
        if ($body !== '' && strlen($body) <= 255) {
            $iid  = instance_id();
            $stmt = $m->prepare('INSERT INTO notes (body, instance_id) VALUES (?, ?)');
            $stmt->bind_param('ss', $body, $iid);
            $stmt->execute();
        }
        header('Location: /');
        exit;
    }

    $res   = $m->query('SELECT body, instance_id, created_at FROM notes ORDER BY id DESC LIMIT 10');
    $notes = $res->fetch_all(MYSQLI_ASSOC);
} catch (Throwable $e) {
    http_response_code(503);
    $error = 'The database is unavailable.';
}
?>
<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <title>Notes</title>
  <style>
    body { font-family: sans-serif; max-width: 640px; margin: 2rem auto; padding: 0 1rem; }
    .meta { color: #666; font-size: 0.85rem; }
    .error { color: #b00020; }
    li { margin-bottom: 0.5rem; }
  </style>
</head>
<body>
  <h1>Notes</h1>
  <p class="meta">Served by instance: <strong><?= h(instance_id()) ?></strong></p>

  <?php if ($error): ?>
    <p class="error"><?= h($error) ?></p>
  <?php else: ?>
    <form method="post">
      <input type="text" name="body" maxlength="255" size="40" placeholder="Write a note" required>
      <button type="submit">Add</button>
    </form>
    <ul>
      <?php foreach ($notes as $n): ?>
        <li>
          <?= h($n['body']) ?>
          <div class="meta"><?= h($n['created_at']) ?> · written via <?= h($n['instance_id']) ?></div>
        </li>
      <?php endforeach; ?>
    </ul>
  <?php endif; ?>
</body>
</html>
