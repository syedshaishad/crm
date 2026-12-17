<?php

/*
| Cross-origin access for the token-authenticated API only.
|
| Native apps do not need this, but browser-based clients (the web preview
| of the mobile app, dashboards, spreadsheet integrations) do. Since the API
| authenticates with Bearer tokens and never cookies, a wildcard origin is
| safe here: there is no ambient credential to ride on.
*/

return [
    'paths' => ['api/*'],

    'allowed_methods' => ['*'],

    'allowed_origins' => ['*'],

    'allowed_origins_patterns' => [],

    'allowed_headers' => ['*'],

    'exposed_headers' => [],

    'max_age' => 3600,

    'supports_credentials' => false,
];
