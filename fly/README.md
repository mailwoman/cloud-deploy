# Deploy Mailwoman on Fly.io

Deploys the hardened distroless Mailwoman HTTP and OGC API image (`ghcr.io/sister-software/mailwoman:13.1.0-distroless`) on Fly.io listening on internal port `9895` with HTTP `/health` checks and a persistent `/data` volume mount.

## Prerequisites

- Install [`flyctl`](https://fly.io/docs/flyctl/install/) and sign in with `fly auth login`.

## Quick Start

1. Clone this repository and enter the `fly/` directory:

   ```bash
   git clone https://github.com/mailwoman/cloud-deploy.git
   cd cloud-deploy/fly
   ```

2. Initialize a Fly.io app from [`fly.toml`](./fly.toml) without deploying yet (choose a unique app name and region when prompted):

   ```bash
   fly launch --copy-config --no-deploy
   ```

3. Create the persistent volume referenced by `[mounts]` in the same region as your app:

   ```bash
   fly volumes create mailwoman_data --region iad --size 10
   ```

4. *(Optional)* Set an offline Ed25519 `mwl1` commercial license key as a Fly secret:

   ```bash
   fly secrets set MAILWOMAN_LICENSE_KEY="mwl1...."
   ```

5. Deploy:

   ```bash
   fly deploy
   ```

## Verify the Deployment

```bash
curl https://<your-app>.fly.dev/health

curl -X POST https://<your-app>.fly.dev/parse \
  -H 'content-type: application/json' \
  -d '{"address":"350 5th Ave, New York, NY 10118"}'
```

## Enabling Geocoding (`/geocode` and `/batch`)

With an empty `/data` volume, Mailwoman boots parse-only (`/health` returns `200`, `/parse` and `/parse/batch` serve bundled neural weights, and `/geocode` returns `503`). After loading a Whos On First candidate gazetteer database onto `/data/wof/candidate.db`, add `MAILWOMAN_CANDIDATE_DB = "/data/wof/candidate.db"` under `[env]` in `fly.toml` and redeploy with `fly deploy`.
