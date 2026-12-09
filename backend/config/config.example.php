<?php
return [
    'host' => '127.0.0.1',
    'database' => 'ai_freelance_platform',
    'port' => 3306,
    'username' => getenv('WORKROOM_DB_USER') ?: 'root',
    'password' => getenv('WORKROOM_DB_PASSWORD') ?: '',
    'debug' => false
];
