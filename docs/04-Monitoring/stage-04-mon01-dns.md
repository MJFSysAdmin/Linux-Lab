## Stage 04 — Registro DNS de `MON01` en `corp.marcelolab.local`

### Alta en `DC01`
- **Nombre FQDN:** `mon01.corp.marcelolab.local`
- **Registro:** tipo `A` apuntando a `10.10.10.20` (con registro `PTR` inverso creado).
- **Resolución verificada:** `Resolve-DnsName mon01.corp.marcelolab.local` devuelve `10.10.10.20`.
