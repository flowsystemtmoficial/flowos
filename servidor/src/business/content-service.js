const businessError = (message, status = 400) => {
  const err = new Error(message);
  err.status = status;
  return err;
};

const businessId = (value) => {
  if (!value || typeof value !== 'string') throw businessError('ID inválido.');
  return value.trim();
};

const mapRevision = (value) => {
  const parsed = parseInt(value, 10);
  return Number.isFinite(parsed) && parsed > 0 ? parsed : 1;
};

export const createContentService = (pool) => {
  const list = async (owner, args = {}) => {
    let query = `
      SELECT *
      FROM aln_business_contents
      WHERE owner_email = $1
    `;
    const params = [owner];

    if (args.status && args.status !== 'todos') {
      params.push(args.status);
      query += ` AND status = $${params.length}`;
    }

    if (args.content_type && args.content_type !== 'todos') {
      params.push(args.content_type);
      query += ` AND content_type = $${params.length}`;
    }

    if (args.search && typeof args.search === 'string' && args.search.trim().length > 0) {
      params.push(`%${args.search.trim()}%`);
      query += ` AND (title ILIKE $${params.length} OR objective ILIKE $${params.length} OR ready_text ILIKE $${params.length})`;
    }

    query += ` ORDER BY updated_at DESC`;

    const rows = (await pool.query(query, params)).rows;

    const summary = {
      total: rows.length,
      a_fazer: rows.filter((r) => r.status === 'a_fazer').length,
      pronto: rows.filter((r) => r.status === 'pronto').length,
      publicado: rows.filter((r) => r.status === 'publicado').length,
      arquivado: rows.filter((r) => r.status === 'arquivado').length,
      imagem: rows.filter((r) => r.content_type === 'imagem').length,
      video: rows.filter((r) => r.content_type === 'video').length,
    };

    return { contents: rows, summary };
  };

  const get = async (owner, args) => {
    const id = businessId(args.id);
    const row = (
      await pool.query(
        `SELECT * FROM aln_business_contents WHERE id = $1 AND owner_email = $2`,
        [id, owner]
      )
    ).rows[0];

    if (!row) throw businessError('Conteúdo não encontrado.', 404);
    return row;
  };

  const save = async (owner, args) => {
    const title = typeof args.title === 'string' ? args.title.trim() : '';
    if (!title) throw businessError('O título do conteúdo é obrigatório.');

    const objective = typeof args.objective === 'string' ? args.objective.trim() : '';
    const visualIdea = typeof args.visual_idea === 'string' ? args.visual_idea.trim() : '';
    const readyText = typeof args.ready_text === 'string' ? args.ready_text.trim() : '';
    const callToAction = typeof args.call_to_action === 'string' ? args.call_to_action.trim() : '';
    
    const validStatuses = ['a_fazer', 'pronto', 'publicado', 'arquivado'];
    const status = validStatuses.includes(args.status) ? args.status : 'a_fazer';

    const validTypes = ['imagem', 'video'];
    const contentType = validTypes.includes(args.content_type) ? args.content_type : 'imagem';

    const attachments = Array.isArray(args.attachments)
      ? args.attachments
      : Array.isArray(args.attachments_json)
      ? args.attachments_json
      : [];

    const db = await pool.connect();
    try {
      await db.query('BEGIN');
      let contentId;

      if (args.id) {
        const id = businessId(args.id);
        const revision = mapRevision(args.revision);
        await db.query('SELECT pg_advisory_xact_lock(hashtextextended($1,0))', [`content:${id}`]);
        const found = (
          await db.query(
            'SELECT revision FROM aln_business_contents WHERE id = $1 AND owner_email = $2 FOR UPDATE',
            [id, owner]
          )
        ).rows[0];

        if (!found) throw businessError('Conteúdo indisponível.', 404);
        if (found.revision !== revision) {
          throw businessError('O conteúdo foi alterado em outra sessão. Recarregue a página.', 409);
        }

        await db.query(
          `
          UPDATE aln_business_contents
          SET title = $1, objective = $2, visual_idea = $3, ready_text = $4,
              call_to_action = $5, status = $6, content_type = $7,
              attachments_json = $8, revision = revision + 1, updated_at = NOW()
          WHERE id = $9 AND owner_email = $10
        `,
          [
            title,
            objective,
            visualIdea,
            readyText,
            callToAction,
            status,
            contentType,
            JSON.stringify(attachments),
            id,
            owner,
          ]
        );
        contentId = id;
      } else {
        const inserted = await db.query(
          `
          INSERT INTO aln_business_contents (
            owner_email, title, objective, visual_idea, ready_text,
            call_to_action, status, content_type, attachments_json
          ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)
          RETURNING id
        `,
          [
            owner,
            title,
            objective,
            visualIdea,
            readyText,
            callToAction,
            status,
            contentType,
            JSON.stringify(attachments),
          ]
        );
        contentId = inserted.rows[0].id;
      }

      await db.query('COMMIT');
      return { id: contentId, success: true };
    } catch (err) {
      await db.query('ROLLBACK');
      throw err;
    } finally {
      db.release();
    }
  };

  const remove = async (owner, args) => {
    const id = businessId(args.id);
    const db = await pool.connect();
    try {
      await db.query('BEGIN');
      const res = await db.query(
        'DELETE FROM aln_business_contents WHERE id = $1 AND owner_email = $2 RETURNING id',
        [id, owner]
      );
      if (res.rowCount === 0) throw businessError('Conteúdo não encontrado.', 404);
      await db.query('COMMIT');
      return { id, success: true };
    } catch (err) {
      await db.query('ROLLBACK');
      throw err;
    } finally {
      db.release();
    }
  };

  return { list, get, save, remove };
};

