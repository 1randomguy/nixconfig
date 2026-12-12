{
  flake.nixosModules.authelia =
    # TODO: move this module to homelab common, and the per service definitions to each service?
    { config, ... }:
    let
      hl = config.homelab;
    in
    {
      # The four scalar Authelia secrets live in one bundled sops file
      # (secrets/chopper/authelia.json), extracted per-key by sops-nix.
      sops.secrets.authelia_jwt_secret = {
        sopsFile = ../../../../secrets/chopper/authelia.json;
        format = "json";
        key = "jwt_secret";
        owner = "authelia-main";
        group = "authelia-main";
      };
      sops.secrets.authelia_storage_encryption = {
        sopsFile = ../../../../secrets/chopper/authelia.json;
        format = "json";
        key = "storage_encryption";
        owner = "authelia-main";
        group = "authelia-main";
      };
      sops.secrets.authelia_session_secret = {
        sopsFile = ../../../../secrets/chopper/authelia.json;
        format = "json";
        key = "session_secret";
        owner = "authelia-main";
        group = "authelia-main";
      };
      sops.secrets.authelia_hmac_secret = {
        sopsFile = ../../../../secrets/chopper/authelia.json;
        format = "json";
        key = "hmac_secret";
        owner = "authelia-main";
        group = "authelia-main";
      };
      sops.secrets.authelia_jwks = {
        sopsFile = ../../../../secrets/chopper/authelia_jwks.pem;
        format = "binary";
        owner = "authelia-main";
        group = "authelia-main";
      };
      sops.secrets.authelia_smtp_password = {
        sopsFile = ../../../../secrets/chopper/authelia.json;
        format = "json";
        key = "smtp_password";
        owner = "authelia-main";
        group = "authelia-main";
      };
      homelab.services.restic.backupDirs = [ "/var/lib/authelia-main" ];

      users.groups.authelia-main = {
        gid = 600;
      };
      users.users.authelia-main = {
        isSystemUser = true;
        uid = 600;
        group = "authelia-main";
      };
      services.authelia.instances.main = {
        enable = true;
        secrets = {
          jwtSecretFile = config.sops.secrets.authelia_jwt_secret.path;
          storageEncryptionKeyFile = config.sops.secrets.authelia_storage_encryption.path;
          sessionSecretFile = config.sops.secrets.authelia_session_secret.path;
          oidcIssuerPrivateKeyFile = config.sops.secrets.authelia_jwks.path;
          oidcHmacSecretFile = config.sops.secrets.authelia_hmac_secret.path;
        };
        environmentVariables = {
          AUTHELIA_NOTIFIER_SMTP_PASSWORD_FILE = config.sops.secrets.authelia_smtp_password.path;
        };
        settings = {
          server = {
            address = "tcp://127.0.0.1:9091";
          };

          log = {
            level = "debug";
            format = "text";
          };

          authentication_backend = {
            file = {
              path = "/var/lib/authelia-main/users_database.yml";
              watch = true;
              search = {
                email = true;
              };
            };
          };

          totp = {
            disable = false;
            issuer = "Shimagumo";
          };

          webauthn = {
            disable = false;
            display_name = "Shimagumo";
            enable_passkey_login = true;
          };

          default_2fa_method = "webauthn";

          # Expose WebAuthn/TOTP in the user settings even though all access
          # control rules are bypass/one_factor. Users who already have a
          # second factor can elevate with it instead of an email code.
          identity_validation.elevated_session.skip_second_factor = true;

          access_control = {
            default_policy = "deny";
            rules = [
              {
                domain = [ "auth.${hl.baseDomain}" ];
                policy = "bypass";
              }
              {
                domain = [ "${hl.baseDomain}" ];
                policy = "one_factor"; # other option: "two_factor"
              }
              {
                domain = [ "*.${hl.baseDomain}" ];
                policy = "bypass"; # other option: "two_factor"
                networks = [
                  "192.168.178.0/24"
                  "100.0.0.0/8"
                ];
              }
              {
                domain = [ "paperless.${hl.baseDomain}" ];
                policy = "two_factor";
              }
              {
                domain = [ "*.${hl.baseDomain}" ];
                policy = "one_factor"; # other option: "two_factor"
              }
            ];
          };

          session = {
            name = "authelia_session";
            expiration = "12h";
            inactivity = "45m";
            remember_me = "1M";
            cookies = [
              {
                domain = "${hl.baseDomain}";
                authelia_url = "https://auth.${hl.baseDomain}";
                default_redirection_url = "https://${hl.baseDomain}";
              }
            ];
            redis.host = "/run/redis-authelia-main/redis.sock";
          };

          regulation = {
            max_retries = 3;
            find_time = "5m";
            ban_time = "15m";
          };

          storage = {
            local = {
              path = "/var/lib/authelia-main/db.sqlite3";
            };
          };

          notifier = {
            disable_startup_check = false;
            smtp = {
              address = "submission://smtp.gmail.com:587";
              username = "bblomberg123@gmail.com";
              sender = "Authelia <bblomberg123@gmail.com>";
            };
          };

          definitions.user_attributes = {
            is_nextcloud_admin = {
              ## Expression to evaluate admin privilege for Nextcloud.
              expression = "'nextcloud-admins' in groups";
            };
          };

          identity_providers.oidc = {
            #claims_policies.nextcloud_userinfo = {
            #    custom_claims.is_nextcloud_admin = {};
            #};
            #
            #scopes.nextcloud_userinfo = {
            #    claims = [ "is_nextcloud_admin" ];
            #};

            clients = [
              {
                client_name = "immich";
                client_id = "Y0Jh7X6m5IdNKEtCJKzKWyeAftze0K0fnyowcZc6a41zHYpOFm3qCdDX.heMFwEbmyhWJBik";
                authorization_policy = "one_factor";
                client_secret = "$pbkdf2-sha512$310000$ey9KSCbGPAdAFap69OTt/A$1OrCIaele2TwjSrLKqbRGa7xLxkKOpCdS7Xa1J7YWZOTeEKpvCK5BMBbG41nQHs552oQwJXyZL8Gtzcntee.og";
                redirect_uris = [
                  "https://immich.${hl.baseDomain}/auth/login"
                  "https://immich.${hl.baseDomain}/user-settings"
                  "app.immich:///oauth-callback"
                ];
                scopes = [
                  "openid"
                  "profile"
                  "email"
                ];
                userinfo_signed_response_alg = "none";
              }
              {
                client_name = "nextcloud";
                client_id = "Almkdw6nFOnuVxDW0SiMsO7RQetCVjJSobtnM.gDnSjvp~Dv2RsRKvPHxg~VOyE9lpY0Jwgz";
                authorization_policy = "one_factor";
                client_secret = "$pbkdf2-sha512$310000$FVEI7Ol..OWJkTFJ2VFe7Q$6JGrmm8UnAAa.YPBcRTOftzrAcE9jdkiq3ZTfFTBRSmc/iDNRwqjnfGTUBi8U9Tw6oYt21Ui9kH2PP20/pGhCw";
                redirect_uris = [ "https://nextcloud.${hl.baseDomain}/apps/user_oidc/code" ];
                scopes = [
                  "openid"
                  "profile"
                  "email"
                  "groups"
                ]; # "nextcloud_userinfo"
                token_endpoint_auth_method = "client_secret_post";
                userinfo_signed_response_alg = "none";
                response_types = [ "code" ];
                grant_types = [ "authorization_code" ];
                require_pkce = true;
                #claims_policy = "nextcloud_userinfo";
                consent_mode = "implicit";
              }
              {
                client_name = "paperless";
                client_id = "DthKlAameH6DvyzCDscRgJRewrGjBfpL9YP5iyrhblj1GbCkjZGfSIJJ99xVPfPc";
                authorization_policy = "two_factor";
                client_secret = "$pbkdf2-sha512$310000$Zf1yrW2wYVFzbYtEFcfPhA$fn7ZQ3IOiULu.NJ6CqUTaguMyQy6mKiE0N/VCWq8RaxWCCdEwjVnarIH2xiQcFWWqPx1k3xGhR5CdCm0d0IjXw";
                redirect_uris = [
                  "https://paperless.${hl.baseDomain}/accounts/oidc/authelia/login/callback/"
                ];
                scopes = [
                  "openid"
                  "profile"
                  "email"
                  "groups"
                ];
                token_endpoint_auth_method = "client_secret_post";
                userinfo_signed_response_alg = "none";
                response_types = [ "code" ];
                grant_types = [ "authorization_code" ];
                require_pkce = true;
                consent_mode = "implicit";
              }
              {
                client_name = "Tailscale";
                client_id = "ZSz0hfAgvaaKJb73mWdBkl4SY3CNycPbPdRY7iwWV4T33wvttJiBMO.4puheou9BOOEeR2bZ";
                authorization_policy = "one_factor";
                client_secret = "$pbkdf2-sha512$310000$DBi/P0LAPrm3z.J3LSNzYw$/R7TPVb88RqTT096qTSWpHfeDBsfaNa6Bcmo5JQCx69NYg0LPOzk0bObZcjtUEW5YDhkOFtBd6Z8ypNdKOCfgw";
                redirect_uris = [ "https://login.tailscale.com/a/oauth_response" ];
                scopes = [
                  "openid"
                  "profile"
                  "email"
                ];
                token_endpoint_auth_method = "client_secret_post";
                userinfo_signed_response_alg = "none";
                response_types = [ "code" ];
                grant_types = [ "authorization_code" ];
                consent_mode = "implicit";
              }
            ];
          };
        };
      };
      services.redis.servers.authelia-main = {
        enable = true;
        user = "authelia-main";
        port = 0;
        unixSocket = "/run/redis-authelia-main/redis.sock";
        unixSocketPerm = 600;
      };
      services.nginx.virtualHosts."auth.${hl.baseDomain}" = {
        enableACME = true;
        acmeRoot = null;
        forceSSL = true;

        locations."/" = {
          proxyPass = "http://127.0.0.1:9091";
          proxyWebsockets = true;
          extraConfig = ''
            # Essential proxy headers for Authelia
            proxy_set_header X-Forwarded-Host $http_host;
            proxy_set_header X-Forwarded-Uri $request_uri;
            proxy_set_header X-Forwarded-Ssl on;

            # Handle redirects properly
            proxy_redirect http:// $scheme://;
            proxy_redirect http://127.0.0.1:9091/ $scheme://$http_host/;

            # WebSocket support
            # proxy_http_version 1.1;
            proxy_set_header Upgrade $http_upgrade;
            proxy_set_header Connection $connection_upgrade;

            # Buffer settings
            proxy_buffering off;
            proxy_buffer_size 4k;
            proxy_buffers 64 4k;
            proxy_busy_buffers_size 8k;

            # Timeout settings
            proxy_read_timeout 86400s;
            proxy_send_timeout 86400s;

            # Don't cache auth responses
            proxy_cache_bypass $cookie_session;
            proxy_no_cache $cookie_session;

            # Security headers passthrough
            proxy_pass_header Server;
          '';
        };
      };
      services.nginx.virtualHosts."${hl.baseDomain}" = {
        enableACME = true;
        acmeRoot = null;
        forceSSL = true;

        locations."= /.well-known/webfinger" = {
          extraConfig = ''
            default_type application/jrd+json;

            # Regex to capture the username between 'acct:' and '@domain'
            # This handles both encoded (: / @) and unencoded (%3A / %40) separators
            set $wf_user "unknown";
            if ($arg_resource ~* "^acct(?::|%3A)(?<username>[^@%]+)(?:@|%40)${hl.baseDomain}$") {
                set $wf_user $username;
            }

            return 200 '{
              "subject": "acct:$wf_user@${hl.baseDomain}",
              "links": [
                {
                  "rel": "http://openid.net/specs/connect/1.0/issuer",
                  "href": "https://auth.${hl.baseDomain}"
                }
              ]
            }';
          '';
        };
      };
    };
}
