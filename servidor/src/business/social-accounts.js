export function normalizeSocialAccount(args) {
  const platform = args.platform;
  if (!['instagram', 'whatsapp'].includes(platform)) throw new Error('Rede social inválida.');
  const name = String(args.name || '').trim();
  if (!name || name.length > 100) throw new Error('Informe um nome de até 100 caracteres.');
  let identifier = String(args.identifier || '').trim();
  if (platform === 'instagram') {
    identifier = identifier.replace(/^@/, '').toLowerCase();
    if (!/^[a-z0-9._]{1,30}$/.test(identifier)) throw new Error('Informe um usuário válido do Instagram.');
  } else {
    identifier = identifier.replace(/[\s()+-]/g, '');
    if (!/^[1-9]\d{7,14}$/.test(identifier)) throw new Error('Informe o telefone com DDI e DDD.');
  }
  return { platform, name, identifier };
}

export function createSocialAccountsService(db) {
  let schema;
  const ready = () => schema ??= db.query(`CREATE TABLE IF NOT EXISTS aln_business_social_accounts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(), owner_email TEXT NOT NULL,
    platform TEXT NOT NULL CHECK(platform IN ('instagram','whatsapp')),
    name VARCHAR(100) NOT NULL, identifier VARCHAR(30) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE(owner_email,platform,identifier)
  );
  CREATE TABLE IF NOT EXISTS aln_business_whatsapp_config (
    owner_email TEXT PRIMARY KEY,
    display_name VARCHAR(150),
    category VARCHAR(100),
    description VARCHAR(256),
    profile_photo_url TEXT,
    catalog JSONB NOT NULL DEFAULT '[]',
    labels JSONB NOT NULL DEFAULT '[]',
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
  );`).catch(error => { schema = null; throw error; });
  return {
    async list(owner) {
      await ready();
      return (await db.query('SELECT id,platform,name,identifier FROM aln_business_social_accounts WHERE owner_email=$1 ORDER BY created_at,id', [owner])).rows;
    },
    async save(owner, args) {
      const {platform,name,identifier} = normalizeSocialAccount(args);
      await ready();
      try {
        const result = args.id
          ? await db.query('UPDATE aln_business_social_accounts SET name=$1,identifier=$2 WHERE id=$3 AND owner_email=$4 AND platform=$5 RETURNING id', [name,identifier,args.id,owner,platform])
          : await db.query('INSERT INTO aln_business_social_accounts(owner_email,platform,name,identifier) VALUES($1,$2,$3,$4) RETURNING id', [owner,platform,name,identifier]);
        if (!result.rows.length) throw new Error('Conta não encontrada.');
        return result.rows[0];
      } catch (error) {
        if (error.code === '23505') throw new Error('Esta conta já está cadastrada nesta rede.');
        throw error;
      }
    },
    async remove(owner, args) {
      await ready();
      const result = await db.query('DELETE FROM aln_business_social_accounts WHERE id=$1 AND owner_email=$2 RETURNING id', [args.id,owner]);
      if (!result.rows.length) throw new Error('Conta não encontrada.');
      return {ok:true};
    },
    async getWhatsappConfig(owner) {
      await ready();
      const res = await db.query(
        'SELECT display_name, category, description, profile_photo_url, catalog, labels FROM aln_business_whatsapp_config WHERE owner_email=$1',
        [owner]
      );
      if (!res.rows.length) {
        return {
          displayName: '',
          category: '',
          description: '',
          profilePhotoUrl: '',
          catalog: [],
          labels: []
        };
      }
      const row = res.rows[0];
      return {
        displayName: row.display_name || '',
        category: row.category || '',
        description: row.description || '',
        profilePhotoUrl: row.profile_photo_url || '',
        catalog: Array.isArray(row.catalog) ? row.catalog : [],
        labels: Array.isArray(row.labels) ? row.labels : []
      };
    },
    async saveWhatsappConfig(owner, args = {}) {
      await ready();
      const displayName = String(args.displayName || '').trim().slice(0, 150);
      const category = String(args.category || '').trim().slice(0, 100);
      const description = String(args.description || '').trim().slice(0, 256);
      const profilePhotoUrl = String(args.profilePhotoUrl || '').trim();
      const catalog = Array.isArray(args.catalog) ? args.catalog : [];
      const labels = Array.isArray(args.labels) ? args.labels : [];

      await db.query(`
        INSERT INTO aln_business_whatsapp_config (owner_email, display_name, category, description, profile_photo_url, catalog, labels, updated_at)
        VALUES ($1, $2, $3, $4, $5, $6, $7, now())
        ON CONFLICT (owner_email) DO UPDATE SET
          display_name = EXCLUDED.display_name,
          category = EXCLUDED.category,
          description = EXCLUDED.description,
          profile_photo_url = EXCLUDED.profile_photo_url,
          catalog = EXCLUDED.catalog,
          labels = EXCLUDED.labels,
          updated_at = now()
      `, [owner, displayName, category, description, profilePhotoUrl, JSON.stringify(catalog), JSON.stringify(labels)]);

      return { ok: true };
    },
  };
}
