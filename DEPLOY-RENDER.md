# Render par deploy karna

Ye folder Render par deploy karne ke liye tayyar hai:

| File | Kaam |
|------|------|
| `Dockerfile` | Odoo 20 + custom addons + seed database ka image |
| `deploy/docker-entrypoint.sh` | DB wait, pehli boot par data restore, Odoo start |
| `deploy/odoo-db.sql.gz` | `odoo` database ka verified dump (74 installed modules, 418 attachments, 10 users) |
| `render.yaml` | Render Blueprint: web service + PostgreSQL 16 |
| `.dockerignore` / `.gitattributes` | Build aur line-endings ke liye |

> Note: maine kuch push nahi kiya - aap khud neeche diye gaye commands chala kar repo update karein.

## 1. GitHub par files push karein

```powershell
cd "C:\Users\Moiz Ahmed\odoo"
git add Dockerfile .dockerignore .gitattributes render.yaml deploy\docker-entrypoint.sh deploy\odoo-db.sql.gz DEPLOY-RENDER.md
git commit -m "Add Render deployment configuration"
git push origin main
```

## 2. Render par deploy karein

1. [dashboard.render.com](https://dashboard.render.com) kholein aur GitHub se sign in karein.
2. **New +** → **Blueprint** → repo `moizinoviotech/odoo` select karein → **Apply**.
3. Render `render.yaml` padh kar khud hi:
   - `odoo` web service (Docker, free plan)
   - `odoo-db` PostgreSQL 16 (free plan)
   banana shuru kar dega.
4. Pehla build 15-30 minute le sakta hai (repo bara hai). Deploy logs dashboard me dikehenge.
5. Deploy complete hone par URL kholein: `https://odoo-XXXX.onrender.com`

Pehli boot par container khud database restore karta hai (2-5 minute), phir Odoo start hota hai.

## 3. Login

- URL: `https://<service>.onrender.com/web/login`
- User: `admin`
- Password: dashboard → `odoo` service → **Environment** → `ADMIN_PASSWD` ki value

## 4. OpenAI (AI Builder / live chat)

Dashboard → `odoo` service → Environment → `OPENAI_API_KEY` me apni key daalein (optional - key ke bina offline fallback chalta hai).

## Free plan ki limits (zaroor parhein)

- **512 MB RAM**: Odoo heavy hai; agar service OOM crash kare to paid plan (kam az kam 2 GB) lena padega.
- **15 min inactivity ke baad sleep**: agla request ~1 minute le sakta hai.
- **Free PostgreSQL 30 din baad expire** ho jata hai - Render us ka data delete kar deta hai. Backup waqt par lein ya paid DB plan lein.
- **Persistent disk nahi**: seed filestore image me hai (redeploy par bhi rahega), lekin site par naye uploads / AI builder se bani sites redeploy par kho jayengi.
- Demo/trial server (port 8070) is deployment me nahi hai - sirf main site.

## Agar kuch fail ho

- **Build fail**: Render logs me package ka naam dekhein; `Dockerfile` me apt package add kar ke dobara push karein.
- **Health check fail**: deploy logs me Odoo ka output dekhein. Zyada tar masla RAM ya DB connection hota hai.
- **DB restore fail**: service logs me `Seed restore finished` line dikehni chahiye. Nahi dikhe to `DATABASE_URL` check karein.
- **Local test (agar Docker install ho)**:
  ```powershell
  docker build -t odoo-render .
  docker run --rm -p 8069:8069 -e DATABASE_URL="postgresql://odoo:1234@host.docker.internal:5433/odoo" odoo-render
  ```

## Files ka summary

- Database dump ka source: local PostgreSQL cluster (`odoo` DB), `pg_dump --schema=public` se nikala gaya aur fresh PG16 par restore test pass hua.
- Filestore: `data/filestore/odoo` image ke andar `/var/lib/odoo/filestore/odoo` par copy hota hai.
- Odoo `web.base.url` deploy par khud `RENDER_EXTERNAL_URL` se set ho jata hai.
