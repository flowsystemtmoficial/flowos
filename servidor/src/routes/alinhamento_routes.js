// ============================================================
// alinhamento_routes.js — Alinhamento APP (organização pessoal: vision board)
// Emulação estilo Convex (path-based) sobre PostgreSQL (tabelas aln_*)
// Tenant = usuário logado (e-mail do JWT compartilhado do FlowOS).
// ============================================================
import { alinhamentoPool } from '../db_alinhamento.js';
import { toConvex, getUserEmailFromRequest, getBaseUrl } from './convex_emu_core.js';

// ── Bootstrap de schema (idempotente, mesmo padrão do fin_*/auto_*) ───────────
export const schemaReady = (async () => {
  try {
    await alinhamentoPool.query(`
      CREATE TABLE IF NOT EXISTS aln_visions (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        titulo VARCHAR(255) NOT NULL,
        descricao_vivida TEXT,
        tipo VARCHAR(30) NOT NULL DEFAULT 'id_pessoal',
        pilar VARCHAR(60),
        ativa BOOLEAN NOT NULL DEFAULT TRUE,
        data_insight DATE NOT NULL DEFAULT CURRENT_DATE,
        data_alvo DATE,
        data_conquista DATE,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_aln_visions_owner ON aln_visions(owner_email, tipo);
      ALTER TABLE aln_visions ADD COLUMN IF NOT EXISTS icone VARCHAR(16);
      ALTER TABLE aln_visions ADD COLUMN IF NOT EXISTS capa_storage_id VARCHAR(255);
      ALTER TABLE aln_visions ADD COLUMN IF NOT EXISTS galeria_storage_ids JSONB DEFAULT '[]'::jsonb;

      -- Itens da página da visão: uma linha por bullet/checkbox/conquista/imagem.
      CREATE TABLE IF NOT EXISTS aln_vision_items (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        vision_id UUID NOT NULL REFERENCES aln_visions(id) ON DELETE CASCADE,
        owner_email VARCHAR(255) NOT NULL,
        secao VARCHAR(20) NOT NULL,
        texto TEXT,
        concluido BOOLEAN NOT NULL DEFAULT FALSE,
        data DATE,
        storage_id VARCHAR(255),
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_aln_items_vision ON aln_vision_items(vision_id, secao, created_at);

      -- ID Pessoal: identidade que conecta visões, metas, conquistas, habilidades e tarefas.
      CREATE TABLE IF NOT EXISTS aln_identities (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        titulo VARCHAR(255) NOT NULL,
        descricao TEXT,
        icone VARCHAR(16),
        capa_storage_id VARCHAR(255),
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_aln_identities_owner ON aln_identities(owner_email);
      ALTER TABLE aln_visions ADD COLUMN IF NOT EXISTS identity_id UUID REFERENCES aln_identities(id) ON DELETE SET NULL;

      CREATE TABLE IF NOT EXISTS aln_identity_items (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        identity_id UUID NOT NULL REFERENCES aln_identities(id) ON DELETE CASCADE,
        owner_email VARCHAR(255) NOT NULL,
        secao VARCHAR(30) NOT NULL,
        texto TEXT,
        storage_id VARCHAR(255),
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE TABLE IF NOT EXISTS aln_goals (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        identity_id UUID NOT NULL REFERENCES aln_identities(id) ON DELETE CASCADE,
        owner_email VARCHAR(255) NOT NULL,
        titulo VARCHAR(255) NOT NULL,
        progresso INTEGER NOT NULL DEFAULT 0,
        data_alvo DATE,
        atingida_em DATE,
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE TABLE IF NOT EXISTS aln_achievements (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        identity_id UUID NOT NULL REFERENCES aln_identities(id) ON DELETE CASCADE,
        owner_email VARCHAR(255) NOT NULL,
        titulo VARCHAR(255) NOT NULL,
        tipo VARCHAR(20) NOT NULL DEFAULT 'conquista',
        data DATE,
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE TABLE IF NOT EXISTS aln_skills (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        identity_id UUID NOT NULL REFERENCES aln_identities(id) ON DELETE CASCADE,
        owner_email VARCHAR(255) NOT NULL,
        nome VARCHAR(255) NOT NULL,
        status VARCHAR(20) NOT NULL DEFAULT 'ativa',
        horas NUMERIC(8,2) NOT NULL DEFAULT 0,
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE TABLE IF NOT EXISTS aln_tasks (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        identity_id UUID NOT NULL REFERENCES aln_identities(id) ON DELETE CASCADE,
        owner_email VARCHAR(255) NOT NULL,
        titulo VARCHAR(255) NOT NULL,
        vital BOOLEAN NOT NULL DEFAULT FALSE,
        data_prevista DATE,
        feita_em DATE,
        minutos INTEGER NOT NULL DEFAULT 0,
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_aln_id_items ON aln_identity_items(identity_id);
      CREATE INDEX IF NOT EXISTS idx_aln_goals_owner ON aln_goals(owner_email, identity_id);
      CREATE INDEX IF NOT EXISTS idx_aln_achievements_owner ON aln_achievements(owner_email, identity_id);
      CREATE INDEX IF NOT EXISTS idx_aln_skills_owner ON aln_skills(owner_email, identity_id);
      CREATE INDEX IF NOT EXISTS idx_aln_tasks_owner ON aln_tasks(owner_email, identity_id);

      -- Batalhas diárias: repetem todo dia; cada dia vencido vira um check-in.
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS diaria BOOLEAN NOT NULL DEFAULT FALSE;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS mau_habito BOOLEAN NOT NULL DEFAULT FALSE;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS como_evitar TEXT;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS gatilho_recaida TEXT;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS nivel_consciencia INTEGER;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS cenario_ideal TEXT;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS cenario_reduzido TEXT;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS cenario_minimo TEXT;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS resposta_rapida TEXT;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS substituicao TEXT;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS consequencia TEXT;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS revisao_funcionou TEXT;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS revisao_melhorar TEXT;
      CREATE TABLE IF NOT EXISTS aln_task_checkins (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        task_id UUID NOT NULL REFERENCES aln_tasks(id) ON DELETE CASCADE,
        owner_email VARCHAR(255) NOT NULL,
        dia DATE NOT NULL,
        minutos INTEGER NOT NULL DEFAULT 0,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        UNIQUE (task_id, dia)
      );
      CREATE INDEX IF NOT EXISTS idx_aln_checkins_owner ON aln_task_checkins(owner_email, dia);

      -- Revisão semanal guiada por ID (semana = segunda-feira da semana revisada).
      CREATE TABLE IF NOT EXISTS aln_reviews (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        identity_id UUID NOT NULL REFERENCES aln_identities(id) ON DELETE CASCADE,
        owner_email VARCHAR(255) NOT NULL,
        semana DATE NOT NULL,
        vitoria TEXT,
        desalinhamento TEXT,
        foco TEXT,
        nota INTEGER,
        foco_task_id UUID REFERENCES aln_tasks(id) ON DELETE SET NULL,
        snapshot JSONB,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW(),
        UNIQUE (identity_id, semana)
      );
      CREATE INDEX IF NOT EXISTS idx_aln_reviews_owner ON aln_reviews(owner_email, semana);

      -- Pilares da Vida Significativa: o "porquê" que sustenta visões, metas, habilidades e hábitos.
      CREATE TABLE IF NOT EXISTS aln_pillars (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        titulo VARCHAR(255) NOT NULL,
        icone VARCHAR(16),
        capa_storage_id VARCHAR(255),
        motivacao TEXT,
        porque TEXT,
        ordem INTEGER NOT NULL DEFAULT 0,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_aln_pillars_owner ON aln_pillars(owner_email, ordem);
      CREATE TABLE IF NOT EXISTS aln_pillar_items (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        pillar_id UUID NOT NULL REFERENCES aln_pillars(id) ON DELETE CASCADE,
        owner_email VARCHAR(255) NOT NULL,
        secao VARCHAR(30) NOT NULL DEFAULT 'topico',
        texto TEXT NOT NULL,
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_aln_pillar_items ON aln_pillar_items(pillar_id);
      ALTER TABLE aln_visions ADD COLUMN IF NOT EXISTS pillar_id UUID REFERENCES aln_pillars(id) ON DELETE SET NULL;
      ALTER TABLE aln_goals ADD COLUMN IF NOT EXISTS pillar_id UUID REFERENCES aln_pillars(id) ON DELETE SET NULL;
      ALTER TABLE aln_skills ADD COLUMN IF NOT EXISTS pillar_id UUID REFERENCES aln_pillars(id) ON DELETE SET NULL;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS pillar_id UUID REFERENCES aln_pillars(id) ON DELETE SET NULL;
      CREATE INDEX IF NOT EXISTS idx_aln_visions_pillar ON aln_visions(pillar_id);
      CREATE INDEX IF NOT EXISTS idx_aln_goals_pillar ON aln_goals(pillar_id);
      CREATE INDEX IF NOT EXISTS idx_aln_skills_pillar ON aln_skills(pillar_id);
      CREATE INDEX IF NOT EXISTS idx_aln_tasks_pillar ON aln_tasks(pillar_id);

      -- Hábitos (tarefas diárias): agenda, blocos de tempo, tempo ideal e versão mini.
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS ativo BOOLEAN NOT NULL DEFAULT TRUE;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS dias_fixos VARCHAR(20);
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS bloco VARCHAR(20);
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS horario VARCHAR(5);
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS frequencia_semanal INTEGER;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS versao_mini INTEGER;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS unidade_habito VARCHAR(24) DEFAULT 'min';
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS qtd_ideal NUMERIC(10,2);
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS qtd_mini NUMERIC(10,2);
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS pillar_ids TEXT;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS livro_id UUID;
      ALTER TABLE aln_task_checkins ADD COLUMN IF NOT EXISTS qtd_feita NUMERIC(10,2);
      ALTER TABLE aln_task_checkins ADD COLUMN IF NOT EXISTS mini BOOLEAN NOT NULL DEFAULT FALSE;

      -- Gerenciamento & Equilíbrio: tempo-alvo por pilar, capacidade da rotina e ajuste na revisão.
      ALTER TABLE aln_pillars ADD COLUMN IF NOT EXISTS meta_semanal_min INTEGER;
      CREATE TABLE IF NOT EXISTS aln_user_settings (
        owner_email VARCHAR(255) PRIMARY KEY,
        capacidade JSONB,
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      ALTER TABLE aln_reviews ADD COLUMN IF NOT EXISTS ajuste TEXT;
      ALTER TABLE aln_reviews ADD COLUMN IF NOT EXISTS pillar_foco_id UUID REFERENCES aln_pillars(id) ON DELETE SET NULL;

      -- Grandes Sonhos (visões tipo grande_sonho): prioridade, categoria, objetivo essencial
      -- e o vision board que serve ao sonho (dream_id nas demais visões).
      ALTER TABLE aln_visions ADD COLUMN IF NOT EXISTS prioridade VARCHAR(10);
      ALTER TABLE aln_visions ADD COLUMN IF NOT EXISTS categoria VARCHAR(60);
      ALTER TABLE aln_visions ADD COLUMN IF NOT EXISTS objetivo_essencial TEXT;
      ALTER TABLE aln_visions ADD COLUMN IF NOT EXISTS dream_id UUID REFERENCES aln_visions(id) ON DELETE SET NULL;
      CREATE INDEX IF NOT EXISTS idx_aln_visions_dream ON aln_visions(dream_id);

      -- Metas: alvo numérico, ciclo (anual → semanal), hierarquia de ciclos e planos de ação.
      ALTER TABLE aln_goals ADD COLUMN IF NOT EXISTS alvo NUMERIC(14,2);
      ALTER TABLE aln_goals ADD COLUMN IF NOT EXISTS atual NUMERIC(14,2) NOT NULL DEFAULT 0;
      ALTER TABLE aln_goals ADD COLUMN IF NOT EXISTS unidade VARCHAR(30);
      ALTER TABLE aln_goals ADD COLUMN IF NOT EXISTS prioridade VARCHAR(10);
      ALTER TABLE aln_goals ADD COLUMN IF NOT EXISTS ciclo VARCHAR(12);
      ALTER TABLE aln_goals ADD COLUMN IF NOT EXISTS parent_id UUID REFERENCES aln_goals(id) ON DELETE SET NULL;
      ALTER TABLE aln_goals ADD COLUMN IF NOT EXISTS revisao TEXT;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS goal_id UUID REFERENCES aln_goals(id) ON DELETE SET NULL;
      CREATE INDEX IF NOT EXISTS idx_aln_goals_parent ON aln_goals(parent_id);
      CREATE INDEX IF NOT EXISTS idx_aln_tasks_goal ON aln_tasks(goal_id);

      -- Conquistas da Jornada: o que funcionou, categoria, dificuldade, projeto (meta), link e início.
      ALTER TABLE aln_achievements ADD COLUMN IF NOT EXISTS o_que_funcionou TEXT;
      ALTER TABLE aln_achievements ADD COLUMN IF NOT EXISTS categoria VARCHAR(60);
      ALTER TABLE aln_achievements ADD COLUMN IF NOT EXISTS dificuldade VARCHAR(10);
      ALTER TABLE aln_achievements ADD COLUMN IF NOT EXISTS goal_id UUID REFERENCES aln_goals(id) ON DELETE SET NULL;
      ALTER TABLE aln_achievements ADD COLUMN IF NOT EXISTS link TEXT;
      ALTER TABLE aln_achievements ADD COLUMN IF NOT EXISTS inicio DATE;

      -- Habilidades Valiosas: propósito, importância, início e materiais (biblioteca, cursos,
      -- pesquisas, mídia), mentores/experts, fontes de inspiração e tópicos & conceitos.
      ALTER TABLE aln_skills ADD COLUMN IF NOT EXISTS proposito TEXT;
      ALTER TABLE aln_skills ADD COLUMN IF NOT EXISTS importancia VARCHAR(10);
      ALTER TABLE aln_skills ADD COLUMN IF NOT EXISTS inicio DATE;
      CREATE TABLE IF NOT EXISTS aln_skill_items (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        skill_id UUID NOT NULL REFERENCES aln_skills(id) ON DELETE CASCADE,
        owner_email VARCHAR(255) NOT NULL,
        tipo VARCHAR(20) NOT NULL,
        titulo VARCHAR(255) NOT NULL,
        autor VARCHAR(255),
        link TEXT,
        status VARCHAR(12) NOT NULL DEFAULT 'quero',
        progresso INTEGER NOT NULL DEFAULT 0,
        horas NUMERIC(8,2) NOT NULL DEFAULT 0,
        notas TEXT,
        aplicacao TEXT,
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_aln_skill_items ON aln_skill_items(skill_id, tipo);

      -- Processos vitais → resultados vitais: habilidade capacita uma meta, metas em foco (máx. 3)
      -- e o histórico de avanços (ritmo real e previsão de conclusão).
      ALTER TABLE aln_skills ADD COLUMN IF NOT EXISTS goal_id UUID REFERENCES aln_goals(id) ON DELETE SET NULL;
      ALTER TABLE aln_goals ADD COLUMN IF NOT EXISTS foco BOOLEAN NOT NULL DEFAULT FALSE;
      CREATE TABLE IF NOT EXISTS aln_goal_progress (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        goal_id UUID NOT NULL REFERENCES aln_goals(id) ON DELETE CASCADE,
        owner_email VARCHAR(255) NOT NULL,
        dia DATE NOT NULL,
        delta NUMERIC(14,2) NOT NULL,
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_aln_goal_progress ON aln_goal_progress(owner_email, dia);

      -- Projetos / Planos de ação: propriedades + itens (vitórias, insights, batalhas, desafios,
      -- melhorias, produtos e serviços, reuniões, sprints, POPs, checklists e documentos).
      CREATE TABLE IF NOT EXISTS aln_projects (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        titulo VARCHAR(255) NOT NULL,
        icone VARCHAR(16),
        tipo VARCHAR(20) NOT NULL DEFAULT 'projeto',
        prioridade VARCHAR(10),
        status VARCHAR(20) NOT NULL DEFAULT 'planejado',
        expectativas TEXT,
        revisao TEXT,
        responsavel VARCHAR(120),
        inicio DATE,
        prazo DATE,
        conclusao DATE,
        vision_id UUID REFERENCES aln_visions(id) ON DELETE SET NULL,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_aln_projects_owner ON aln_projects(owner_email);
      CREATE TABLE IF NOT EXISTS aln_project_items (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        project_id UUID NOT NULL REFERENCES aln_projects(id) ON DELETE CASCADE,
        owner_email VARCHAR(255) NOT NULL,
        tipo VARCHAR(20) NOT NULL,
        titulo VARCHAR(255) NOT NULL,
        texto TEXT,
        data DATE,
        data_fim DATE,
        concluido BOOLEAN NOT NULL DEFAULT FALSE,
        storage_id VARCHAR(255),
        link TEXT,
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_aln_project_items ON aln_project_items(project_id, tipo);
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS project_id UUID REFERENCES aln_projects(id) ON DELETE SET NULL;
      ALTER TABLE aln_goals ADD COLUMN IF NOT EXISTS project_id UUID REFERENCES aln_projects(id) ON DELETE SET NULL;
      ALTER TABLE aln_achievements ADD COLUMN IF NOT EXISTS project_id UUID REFERENCES aln_projects(id) ON DELETE SET NULL;
      CREATE INDEX IF NOT EXISTS idx_aln_tasks_project ON aln_tasks(project_id);
      CREATE INDEX IF NOT EXISTS idx_aln_goals_project ON aln_goals(project_id);

      -- Tarefas Vitais: cadastros de apoio (canais, clientes, temas de conteúdo, consultorias).
      CREATE TABLE IF NOT EXISTS aln_cadastros (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        tipo VARCHAR(20) NOT NULL,
        nome VARCHAR(255) NOT NULL,
        icone VARCHAR(16),
        plataforma VARCHAR(20),
        descricao TEXT,
        link TEXT,
        ativo BOOLEAN NOT NULL DEFAULT TRUE,
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_aln_cadastros_owner ON aln_cadastros(owner_email, tipo);
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS evento BOOLEAN NOT NULL DEFAULT FALSE;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS data_inicio DATE;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS data_fim DATE;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS tempo_esperado INTEGER;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS tipo_tarefa VARCHAR(20);
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS prioridade VARCHAR(10);
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS status VARCHAR(20);
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS recorrencia VARCHAR(20);
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS recorrencia_intervalo INTEGER;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS habit_id UUID REFERENCES aln_tasks(id) ON DELETE SET NULL;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS top3 BOOLEAN NOT NULL DEFAULT FALSE;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS material_id UUID REFERENCES aln_skill_items(id) ON DELETE SET NULL;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS tipo_conteudo VARCHAR(20);
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS status_conteudo VARCHAR(20);
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS nota_rapida TEXT;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS imagens JSONB;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS tema_id UUID REFERENCES aln_cadastros(id) ON DELETE SET NULL;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS canal_id UUID REFERENCES aln_cadastros(id) ON DELETE SET NULL;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS cliente_id UUID REFERENCES aln_cadastros(id) ON DELETE SET NULL;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS consultoria_id UUID REFERENCES aln_cadastros(id) ON DELETE SET NULL;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS link_conteudo TEXT;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS kpis JSONB;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS responsavel VARCHAR(120);
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS reuniao_id UUID REFERENCES aln_project_items(id) ON DELETE SET NULL;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS proxima_id UUID;
      -- Planejamento & Execução: tarefa executa uma batalha vital do projeto; projetos em foco (máx. 3).
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS batalha_id UUID REFERENCES aln_project_items(id) ON DELETE SET NULL;
      CREATE INDEX IF NOT EXISTS idx_aln_tasks_batalha ON aln_tasks(batalha_id);
      ALTER TABLE aln_projects ADD COLUMN IF NOT EXISTS foco BOOLEAN NOT NULL DEFAULT FALSE;

      -- Sistema Triforce (Alinhamento & Significado · Foco Seletivo · Motivação Autônoma)
      -- Os 3 inimigos medidos na revisão semanal (1 = baixo … 5 = alto).
      ALTER TABLE aln_reviews ADD COLUMN IF NOT EXISTS ansiedade INTEGER;
      ALTER TABLE aln_reviews ADD COLUMN IF NOT EXISTS estresse INTEGER;
      ALTER TABLE aln_reviews ADD COLUMN IF NOT EXISTS procrastinacao INTEGER;
      -- Anti-procrastinação e energia da tarefa.
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS primeiro_passo TEXT;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS adiamentos INTEGER NOT NULL DEFAULT 0;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS trava VARCHAR(20);
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS energia VARCHAR(10);
      -- Energia do dia (check-in 1–5).
      CREATE TABLE IF NOT EXISTS aln_energy_checkins (
        owner_email VARCHAR(255) NOT NULL,
        dia DATE NOT NULL,
        nivel INTEGER NOT NULL,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        PRIMARY KEY (owner_email, dia)
      );
      -- Dinheiro: orçamento e investido em projetos e metas.
      ALTER TABLE aln_projects ADD COLUMN IF NOT EXISTS orcamento NUMERIC(14,2);
      ALTER TABLE aln_projects ADD COLUMN IF NOT EXISTS investido NUMERIC(14,2);
      ALTER TABLE aln_goals ADD COLUMN IF NOT EXISTS orcamento NUMERIC(14,2);
      ALTER TABLE aln_goals ADD COLUMN IF NOT EXISTS investido NUMERIC(14,2);
      -- Pertencimento: para quem isso importa + parceiros de compromisso.
      ALTER TABLE aln_projects ADD COLUMN IF NOT EXISTS para_quem TEXT;
      ALTER TABLE aln_visions ADD COLUMN IF NOT EXISTS para_quem TEXT;
      CREATE TABLE IF NOT EXISTS aln_parceiros (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        nome VARCHAR(120) NOT NULL,
        email VARCHAR(255),
        papel VARCHAR(120),
        ativo BOOLEAN NOT NULL DEFAULT TRUE,
        ultimo_envio DATE,
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_aln_parceiros_owner ON aln_parceiros(owner_email);
      -- Lista do Não: o que foi conscientemente deixado de lado (por agora).
      CREATE TABLE IF NOT EXISTS aln_lista_nao (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        texto VARCHAR(255) NOT NULL,
        motivo TEXT,
        revisitar_em DATE,
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_aln_lista_nao_owner ON aln_lista_nao(owner_email);

      -- 5 Pilares da Vida Produtiva: cada Pilar da Vida pertence a um nível da pirâmide
      -- (1 Sobrevivência · 2 Segurança · 3 Tempo de Qualidade · 4 Resultados · 5 Alta Performance).
      ALTER TABLE aln_pillars ADD COLUMN IF NOT EXISTS nivel_piramide INTEGER;
      -- Planejamento de 12 semanas: ciclo com metas/projetos, placar semanal e revisão de ciclo.
      CREATE TABLE IF NOT EXISTS aln_ciclos (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        titulo VARCHAR(255) NOT NULL,
        inicio DATE NOT NULL,
        fim DATE NOT NULL,
        visao TEXT,
        status VARCHAR(12) NOT NULL DEFAULT 'ativo',
        revisao TEXT,
        aprendizados TEXT,
        nota INTEGER,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_aln_ciclos_owner ON aln_ciclos(owner_email, inicio DESC);
      ALTER TABLE aln_goals ADD COLUMN IF NOT EXISTS ciclo_id UUID REFERENCES aln_ciclos(id) ON DELETE SET NULL;
      ALTER TABLE aln_projects ADD COLUMN IF NOT EXISTS ciclo_id UUID REFERENCES aln_ciclos(id) ON DELETE SET NULL;
      -- Tempo de Qualidade: pessoas importantes e momentos com elas.
      CREATE TABLE IF NOT EXISTS aln_pessoas (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        nome VARCHAR(120) NOT NULL,
        relacao VARCHAR(60),
        icone VARCHAR(16),
        frequencia_dias INTEGER,
        notas TEXT,
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_aln_pessoas_owner ON aln_pessoas(owner_email);
      CREATE TABLE IF NOT EXISTS aln_momentos (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        pessoa_id UUID REFERENCES aln_pessoas(id) ON DELETE CASCADE,
        owner_email VARCHAR(255) NOT NULL,
        dia DATE NOT NULL,
        minutos INTEGER,
        tipo VARCHAR(20),
        descricao TEXT,
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_aln_momentos_owner ON aln_momentos(owner_email, dia DESC);
      -- Check-in do dia: energia + saúde (sono, exercício) + descanso e autocuidado.
      ALTER TABLE aln_energy_checkins ALTER COLUMN nivel DROP NOT NULL;
      ALTER TABLE aln_energy_checkins ADD COLUMN IF NOT EXISTS sono_horas NUMERIC(4,1);
      ALTER TABLE aln_energy_checkins ADD COLUMN IF NOT EXISTS exercicio_min INTEGER;
      ALTER TABLE aln_energy_checkins ADD COLUMN IF NOT EXISTS descanso BOOLEAN;
      ALTER TABLE aln_energy_checkins ADD COLUMN IF NOT EXISTS autocuidado BOOLEAN;
      -- Segurança financeira (o compromisso mensal vem do app Financeiro).
      ALTER TABLE aln_user_settings ADD COLUMN IF NOT EXISTS renda_mensal NUMERIC(14,2);
      ALTER TABLE aln_user_settings ADD COLUMN IF NOT EXISTS reserva_atual NUMERIC(14,2);
      ALTER TABLE aln_user_settings ADD COLUMN IF NOT EXISTS reserva_meta_meses INTEGER;

      -- Zona de Alinhamento (Crie → Siga → Revise → Reforço).
      -- Revisão semanal única (geral): linha de aln_reviews sem ID (vitoria = o que funcionou,
      -- desalinhamento = o que melhorar). As revisões por ID continuam como reflexão opcional.
      ALTER TABLE aln_reviews ALTER COLUMN identity_id DROP NOT NULL;
      CREATE UNIQUE INDEX IF NOT EXISTS uq_aln_reviews_geral ON aln_reviews(owner_email, semana) WHERE identity_id IS NULL;
      -- Fechamento do dia (microciclo diário).
      CREATE TABLE IF NOT EXISTS aln_fechamentos (
        owner_email VARCHAR(255) NOT NULL,
        dia DATE NOT NULL,
        funcionou TEXT,
        melhorar TEXT,
        insight TEXT,
        nota INTEGER,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW(),
        PRIMARY KEY (owner_email, dia)
      );
      -- Revisão anual (macrociclo do ano).
      CREATE TABLE IF NOT EXISTS aln_revisoes_ano (
        owner_email VARCHAR(255) NOT NULL,
        ano INTEGER NOT NULL,
        destaques TEXT,
        licoes TEXT,
        palavra VARCHAR(60),
        nota INTEGER,
        proximo TEXT,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW(),
        PRIMARY KEY (owner_email, ano)
      );
      -- Reforço: decisões tomadas na revisão do ciclo (metas, sonhos, pilares, projetos).
      ALTER TABLE aln_ciclos ADD COLUMN IF NOT EXISTS reforco JSONB;

      -- Horizonte 8: Valores & ID — Ideias Governantes (O quê? Visão · Por quê? Propósito · Como agir? Valores).
      CREATE TABLE IF NOT EXISTS aln_governantes (
        owner_email VARCHAR(255) PRIMARY KEY,
        visao TEXT,
        proposito TEXT,
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      -- Hierarquia de valores (globais, acima dos IDs): categoria = bem_estar (Autonomia) · maestria (Competência)
      -- · legado (Pertencimento); tipo = fim (estado emocional) | meio.
      CREATE TABLE IF NOT EXISTS aln_valores (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        nome VARCHAR(120) NOT NULL,
        emoji VARCHAR(16),
        declaracao TEXT,
        porque TEXT,
        categoria VARCHAR(20),
        tipo VARCHAR(8),
        ordem INTEGER NOT NULL DEFAULT 0,
        origem TEXT,
        dia_mudanca TEXT,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_aln_valores_owner ON aln_valores(owner_email, categoria, ordem);
      -- O que honra cada valor: ID, visão/sonho, meta, projeto, pilar.
      CREATE TABLE IF NOT EXISTS aln_valor_links (
        valor_id UUID NOT NULL REFERENCES aln_valores(id) ON DELETE CASCADE,
        owner_email VARCHAR(255) NOT NULL,
        ref_tipo VARCHAR(20) NOT NULL,
        ref_id UUID NOT NULL,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        PRIMARY KEY (valor_id, ref_tipo, ref_id)
      );
      CREATE INDEX IF NOT EXISTS idx_aln_valor_links_ref ON aln_valor_links(owner_email, ref_tipo, ref_id);
      -- Motivações Centrais (princípios guia curtos).
      CREATE TABLE IF NOT EXISTS aln_motivacoes (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        texto TEXT NOT NULL,
        destaque VARCHAR(80),
        detalhe TEXT,
        ordem INTEGER NOT NULL DEFAULT 0,
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_aln_motivacoes_owner ON aln_motivacoes(owner_email, ordem);
      -- Dharma Code: melhores decisões (reação das pessoas, como me senti/confiança, resultado, valores honrados).
      CREATE TABLE IF NOT EXISTS aln_dharma (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        decisao TEXT NOT NULL,
        reacao TEXT,
        sentimento TEXT,
        confianca INTEGER,
        resultado TEXT,
        valores UUID[] NOT NULL DEFAULT '{}',
        avaliacao JSONB,
        data DATE,
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_aln_dharma_owner ON aln_dharma(owner_email, created_at DESC);
      -- True Fans: quem acredita em você desde o início.
      ALTER TABLE aln_pessoas ADD COLUMN IF NOT EXISTS true_fan BOOLEAN NOT NULL DEFAULT FALSE;

      -- Yin Yang da Vida Significativa: preserve os princípios (Yin) · estimule o progresso (Yang).
      ALTER TABLE aln_governantes ADD COLUMN IF NOT EXISTS visao_infinita TEXT;
      ALTER TABLE aln_visions ADD COLUMN IF NOT EXISTS contribuicao_infinita TEXT;
      ALTER TABLE aln_goals ADD COLUMN IF NOT EXISTS audaciosa BOOLEAN NOT NULL DEFAULT FALSE;
      CREATE TABLE IF NOT EXISTS aln_tracos (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        texto TEXT NOT NULL,
        emoji VARCHAR(16),
        ordem INTEGER NOT NULL DEFAULT 0,
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_aln_tracos_owner ON aln_tracos(owner_email, ordem);

      -- As 3 Forças Internas: contribuições para a tribo (giving back) e cultivo diário no fechamento do dia.
      CREATE TABLE IF NOT EXISTS aln_contribuicoes (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        dia DATE NOT NULL,
        descricao TEXT NOT NULL,
        tipo VARCHAR(20),
        tribo VARCHAR(80),
        pessoa_id UUID REFERENCES aln_pessoas(id) ON DELETE SET NULL,
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_aln_contribuicoes_owner ON aln_contribuicoes(owner_email, dia DESC);
      ALTER TABLE aln_fechamentos ADD COLUMN IF NOT EXISTS autonomia BOOLEAN;
      ALTER TABLE aln_fechamentos ADD COLUMN IF NOT EXISTS aprendi BOOLEAN;
      ALTER TABLE aln_fechamentos ADD COLUMN IF NOT EXISTS contribui BOOLEAN;
      ALTER TABLE aln_reviews ADD COLUMN IF NOT EXISTS decisoes_proprias INTEGER;

      -- Horizonte 6: Os 3 Pilares da Vida Significativa — cada pilar ligado a uma força interna.
      ALTER TABLE aln_pillars ADD COLUMN IF NOT EXISTS forca VARCHAR(20);
      UPDATE aln_pillars SET titulo = 'Desenvolvimento Pessoal'
       WHERE titulo = 'Crescimento Pessoal / Aprendizado contínuo';
      UPDATE aln_pillars SET forca = CASE
          WHEN titulo ~* '(bem[- ]?estar|sa[uú]de)' THEN 'autonomia'
          WHEN titulo ~* '(desenvolvimento|crescimento|aprendizado)' THEN 'competencia'
          WHEN titulo ~* '(carreira|profissional|trabalho)' THEN 'pertencimento'
        END
       WHERE forca IS NULL AND titulo ~* '(bem[- ]?estar|sa[uú]de|desenvolvimento|crescimento|aprendizado|carreira|profissional|trabalho)';
      -- Bem-estar: dia ideal, vida ideal e a semana ideal (dia × bloco → pilar/atividade).
      ALTER TABLE aln_user_settings ADD COLUMN IF NOT EXISTS dia_ideal TEXT;
      ALTER TABLE aln_user_settings ADD COLUMN IF NOT EXISTS vida_ideal TEXT;
      CREATE TABLE IF NOT EXISTS aln_semana_ideal (
        owner_email VARCHAR(255) NOT NULL,
        dow INTEGER NOT NULL,
        bloco VARCHAR(10) NOT NULL,
        pillar_id UUID REFERENCES aln_pillars(id) ON DELETE SET NULL,
        atividade TEXT,
        minutos INTEGER,
        PRIMARY KEY (owner_email, dow, bloco)
      );
      -- Desenvolvimento Pessoal: tarefa travada por "não me sinto capaz" → habilidade que a destrava.
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS skill_id UUID REFERENCES aln_skills(id) ON DELETE SET NULL;
      -- Carreira: contribuições por pilar e a pergunta "minha carreira está alinhada aos meus valores?".
      ALTER TABLE aln_contribuicoes ADD COLUMN IF NOT EXISTS pillar_id UUID REFERENCES aln_pillars(id) ON DELETE SET NULL;
      ALTER TABLE aln_ciclos ADD COLUMN IF NOT EXISTS carreira_alinhada INTEGER;

      -- Horizonte 5: Hábitos & Rotina — Fogg (motivação + habilidade + gatilho), 4 estágios do hábito,
      -- 6 elementos da simplicidade e rotinas de pré-performance (rituais mentais).
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS gatilho TEXT;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS desejo TEXT;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS recompensa TEXT;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS motivacao INTEGER;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS simplicidade JSONB;
      CREATE TABLE IF NOT EXISTS aln_rituais (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        titulo TEXT NOT NULL,
        icone VARCHAR(16),
        destino TEXT,
        mente TEXT,
        sentimento TEXT,
        gatilhos TEXT,
        inspiracao TEXT,
        inspiracao_link TEXT,
        pistas TEXT,
        passos JSONB NOT NULL DEFAULT '[]'::jsonb,
        ativo BOOLEAN NOT NULL DEFAULT TRUE,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_aln_rituais_owner ON aln_rituais(owner_email);
      CREATE TABLE IF NOT EXISTS aln_ritual_execucoes (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        ritual_id UUID NOT NULL REFERENCES aln_rituais(id) ON DELETE CASCADE,
        task_id UUID REFERENCES aln_tasks(id) ON DELETE SET NULL,
        dia DATE NOT NULL,
        pronta BOOLEAN NOT NULL,
        nota TEXT,
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_aln_ritual_exec ON aln_ritual_execucoes(ritual_id, dia DESC);
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS ritual_id UUID REFERENCES aln_rituais(id) ON DELETE SET NULL;
      -- Revisão do ciclo: resultado atingido → mantém o processo; senão → muda o processo.
      ALTER TABLE aln_goals ADD COLUMN IF NOT EXISTS processo VARCHAR(10);

      -- Horizonte 3: Habilidades Valiosas — hard × soft, campo de atuação do ID, projeto e revisão do ciclo.
      ALTER TABLE aln_skills ADD COLUMN IF NOT EXISTS tipo VARCHAR(10);
      ALTER TABLE aln_skills ADD COLUMN IF NOT EXISTS project_id UUID REFERENCES aln_projects(id) ON DELETE SET NULL;
      ALTER TABLE aln_identities ADD COLUMN IF NOT EXISTS campo_atuacao TEXT;
      ALTER TABLE aln_ciclos ADD COLUMN IF NOT EXISTS skill_destravou UUID REFERENCES aln_skills(id) ON DELETE SET NULL;
      ALTER TABLE aln_ciclos ADD COLUMN IF NOT EXISTS skill_faltou UUID REFERENCES aln_skills(id) ON DELETE SET NULL;

      -- Horizonte 2: Planos de Ação — pilar e "por que agora?", horas estimadas, Diário de Performance e
      -- Gráfico de Mensuração de Performance (controle interno · externo · não controlo).
      ALTER TABLE aln_projects ADD COLUMN IF NOT EXISTS pillar_id UUID REFERENCES aln_pillars(id) ON DELETE SET NULL;
      ALTER TABLE aln_projects ADD COLUMN IF NOT EXISTS por_que_agora TEXT;
      ALTER TABLE aln_projects ADD COLUMN IF NOT EXISTS horas_estimadas NUMERIC(8,1);
      ALTER TABLE aln_user_settings ADD COLUMN IF NOT EXISTS fatores_seed BOOLEAN;
      CREATE TABLE IF NOT EXISTS aln_fatores_performance (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        nome VARCHAR(160) NOT NULL,
        quadrante VARCHAR(15) NOT NULL,
        estado VARCHAR(10),
        ordem INTEGER NOT NULL DEFAULT 0,
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_aln_fatores_owner ON aln_fatores_performance(owner_email);
      CREATE TABLE IF NOT EXISTS aln_diario_performance (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        dia DATE NOT NULL,
        project_id UUID REFERENCES aln_projects(id) ON DELETE SET NULL,
        task_id UUID REFERENCES aln_tasks(id) ON DELETE SET NULL,
        titulo TEXT,
        horas NUMERIC(5,2),
        olhos TEXT,
        visao_entusiasmo TEXT,
        real_motivo TEXT,
        obstaculos TEXT,
        palavras JSONB NOT NULL DEFAULT '{}'::jsonb,
        nota TEXT,
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_aln_diario_owner ON aln_diario_performance(owner_email, dia DESC);

      -- Dias do Ciclo: registro diário (mente, sono, saúde, rituais, produtividade, conquistas e revisão).
      CREATE TABLE IF NOT EXISTS aln_dias (
        owner_email VARCHAR(255) NOT NULL,
        dia DATE NOT NULL,
        como_me_sinto INTEGER,
        mindset TEXT,
        foco_semana TEXT,
        disciplina INTEGER,
        produtividade INTEGER,
        hora_dormi VARCHAR(5),
        hora_acordei VARCHAR(5),
        minutos_sono_manual INTEGER,
        observacoes_sono TEXT,
        sonho TEXT,
        garrafas INTEGER,
        refeicoes INTEGER,
        refeicoes_saudaveis INTEGER,
        total_kcal INTEGER,
        dieta BOOLEAN,
        treinar BOOLEAN,
        treinos TEXT,
        treino_min INTEGER,
        meditacao_manha BOOLEAN,
        meditacao_noite BOOLEAN,
        meditacao_min INTEGER,
        leitura BOOLEAN,
        leitura_min INTEGER,
        pesquisar BOOLEAN,
        visualizacao BOOLEAN,
        tempo_produtivo_manual INTEGER,
        conquista_dia TEXT,
        conquista_id UUID REFERENCES aln_achievements(id) ON DELETE SET NULL,
        gratidao TEXT,
        tipo_revisao VARCHAR(10),
        revisao TEXT,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW(),
        PRIMARY KEY (owner_email, dia)
      );
      ALTER TABLE aln_dias ADD COLUMN IF NOT EXISTS notas_maus_habitos TEXT;
      ALTER TABLE aln_user_settings ADD COLUMN IF NOT EXISTS meta_agua_l NUMERIC(4,1);
      ALTER TABLE aln_user_settings ADD COLUMN IF NOT EXISTS garrafa_ml INTEGER;
      ALTER TABLE aln_user_settings ADD COLUMN IF NOT EXISTS meta_kcal INTEGER;
      ALTER TABLE aln_user_settings ADD COLUMN IF NOT EXISTS meta_sono_h NUMERIC(3,1);
      ALTER TABLE aln_user_settings ADD COLUMN IF NOT EXISTS meta_produtivo_min INTEGER;

      -- Diário de Gratidão: cada gratidão conectada aos Dias em que você agradeceu por ela.
      CREATE TABLE IF NOT EXISTS aln_gratidao (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        titulo VARCHAR(200) NOT NULL,
        icone VARCHAR(16),
        categoria VARCHAR(60),
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_aln_gratidao_owner ON aln_gratidao(owner_email);
      CREATE TABLE IF NOT EXISTS aln_gratidao_dias (
        gratidao_id UUID NOT NULL REFERENCES aln_gratidao(id) ON DELETE CASCADE,
        owner_email VARCHAR(255) NOT NULL,
        dia DATE NOT NULL,
        nota TEXT,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        PRIMARY KEY (gratidao_id, dia)
      );
      CREATE INDEX IF NOT EXISTS idx_aln_gratidao_dias_owner ON aln_gratidao_dias(owner_email, dia);
      -- Álbum de fotos de cada gratidão (arquivo em /uploads).
      CREATE TABLE IF NOT EXISTS aln_gratidao_fotos (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        gratidao_id UUID NOT NULL REFERENCES aln_gratidao(id) ON DELETE CASCADE,
        owner_email VARCHAR(255) NOT NULL,
        storage_id VARCHAR(255) NOT NULL,
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_aln_gratidao_fotos_gratidao ON aln_gratidao_fotos(gratidao_id);

      -- Itens & Cardápio: alimentos (tabela nutricional por porção, lista de compras) e refeições/receitas.
      CREATE TABLE IF NOT EXISTS aln_alimentos (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        nome VARCHAR(160) NOT NULL,
        icone VARCHAR(16),
        em_falta BOOLEAN NOT NULL DEFAULT FALSE,
        dieta TEXT,
        categoria VARCHAR(20),
        qtd_comprar VARCHAR(60),
        porcao VARCHAR(60),
        kcal NUMERIC(10,2),
        carbs NUMERIC(10,2),
        proteina NUMERIC(10,2),
        gord_totais NUMERIC(10,2),
        saturadas NUMERIC(10,2),
        trans NUMERIC(10,2),
        fibra NUMERIC(10,2),
        sodio NUMERIC(10,2),
        acucar NUMERIC(10,2),
        beneficios TEXT,
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_aln_alimentos_owner ON aln_alimentos(owner_email);
      CREATE TABLE IF NOT EXISTS aln_refeicoes (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        nome VARCHAR(160) NOT NULL,
        icone VARCHAR(16),
        tipo VARCHAR(20) NOT NULL DEFAULT 'receita',
        preparo TEXT,
        tempo_min INTEGER,
        porcoes_rende INTEGER NOT NULL DEFAULT 1,
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_aln_refeicoes_owner ON aln_refeicoes(owner_email);
      CREATE TABLE IF NOT EXISTS aln_refeicao_itens (
        refeicao_id UUID NOT NULL REFERENCES aln_refeicoes(id) ON DELETE CASCADE,
        alimento_id UUID NOT NULL REFERENCES aln_alimentos(id) ON DELETE CASCADE,
        porcoes NUMERIC(6,2) NOT NULL DEFAULT 1,
        ordem INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (refeicao_id, alimento_id)
      );
      -- Refeições & Receitas: dieta, saudável?, benefícios e conexão com os Dias (o que comi).
      ALTER TABLE aln_refeicoes ADD COLUMN IF NOT EXISTS dieta TEXT;
      ALTER TABLE aln_refeicoes ADD COLUMN IF NOT EXISTS saudavel BOOLEAN;
      ALTER TABLE aln_refeicoes ADD COLUMN IF NOT EXISTS beneficios TEXT;
      CREATE TABLE IF NOT EXISTS aln_refeicao_dias (
        refeicao_id UUID NOT NULL REFERENCES aln_refeicoes(id) ON DELETE CASCADE,
        owner_email VARCHAR(255) NOT NULL,
        dia DATE NOT NULL,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        PRIMARY KEY (refeicao_id, dia)
      );
      CREATE INDEX IF NOT EXISTS idx_aln_refeicao_dias_owner ON aln_refeicao_dias(owner_email, dia);

      -- Corridas: treinos de corrida (pace, RP, esforço e intervalado).
      CREATE TABLE IF NOT EXISTS aln_corridas (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        dia DATE NOT NULL,
        tipo VARCHAR(20) NOT NULL DEFAULT 'rodagem',
        periodo VARCHAR(12),
        tempo_min NUMERIC(7,2),
        distancia_km NUMERIC(7,2),
        velocidade INTEGER,
        notas TEXT,
        esforco_fisico INTEGER,
        esforco_mental INTEGER,
        descanso_seg INTEGER,
        distancia_tiro_m INTEGER,
        numero_tiros INTEGER,
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_aln_corridas_owner ON aln_corridas(owner_email, dia DESC);

      -- Horizonte 7: As 3 Visões Infinitas (legado · experiências de vida · transformação pessoal).
      CREATE TABLE IF NOT EXISTS aln_visoes_infinitas (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        tipo VARCHAR(20) NOT NULL,
        declaracao TEXT,
        intrinseca TEXT,
        contribuintes TEXT,
        beneficiarios TEXT,
        pilares JSONB,
        sentimento INTEGER,
        sentimento_em DATE,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW(),
        UNIQUE (owner_email, tipo)
      );
      -- Valores do topo e IDs que a visão honra; pessoas que continuariam o bastão.
      CREATE TABLE IF NOT EXISTS aln_vi_links (
        vi_id UUID NOT NULL REFERENCES aln_visoes_infinitas(id) ON DELETE CASCADE,
        owner_email VARCHAR(255) NOT NULL,
        ref_tipo VARCHAR(20) NOT NULL,
        ref_id UUID NOT NULL,
        PRIMARY KEY (vi_id, ref_tipo, ref_id)
      );
      -- Grande sonho = passo finito de uma visão infinita.
      ALTER TABLE aln_visions ADD COLUMN IF NOT EXISTS visao_infinita_id UUID REFERENCES aln_visoes_infinitas(id) ON DELETE SET NULL;

      -- 5 Pilares da ID Pessoal Poderosa.
      ALTER TABLE aln_identities ADD COLUMN IF NOT EXISTS autoimagem TEXT;
      ALTER TABLE aln_identity_items ADD COLUMN IF NOT EXISTS extra TEXT;
      -- O ID escolhe traços e motivações globais que encarna (valores usam aln_valor_links, ref 'identidade').
      CREATE TABLE IF NOT EXISTS aln_id_links (
        identity_id UUID NOT NULL REFERENCES aln_identities(id) ON DELETE CASCADE,
        owner_email VARCHAR(255) NOT NULL,
        ref_tipo VARCHAR(20) NOT NULL,
        ref_id UUID NOT NULL,
        PRIMARY KEY (identity_id, ref_tipo, ref_id)
      );
      -- Padrões Inquestionáveis (com hábito ligado = cumprimento automático).
      CREATE TABLE IF NOT EXISTS aln_padroes (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        identity_id UUID NOT NULL REFERENCES aln_identities(id) ON DELETE CASCADE,
        texto TEXT NOT NULL,
        tipo VARCHAR(12),
        habit_id UUID REFERENCES aln_tasks(id) ON DELETE SET NULL,
        ativo BOOLEAN NOT NULL DEFAULT TRUE,
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_aln_padroes_owner ON aln_padroes(owner_email, identity_id);
      CREATE TABLE IF NOT EXISTS aln_padrao_checks (
        padrao_id UUID NOT NULL REFERENCES aln_padroes(id) ON DELETE CASCADE,
        owner_email VARCHAR(255) NOT NULL,
        dia DATE NOT NULL,
        cumprido BOOLEAN NOT NULL,
        PRIMARY KEY (padrao_id, dia)
      );
      -- Termômetro do reconhecimento: "esta semana agi como alguém que é visto assim?" (1–5).
      CREATE TABLE IF NOT EXISTS aln_reconhecimento_checks (
        item_id UUID NOT NULL REFERENCES aln_identity_items(id) ON DELETE CASCADE,
        owner_email VARCHAR(255) NOT NULL,
        semana DATE NOT NULL,
        nota INTEGER NOT NULL,
        PRIMARY KEY (item_id, semana)
      ); -- próxima ocorrência já gerada (recorrência)
      CREATE INDEX IF NOT EXISTS idx_aln_tasks_canal ON aln_tasks(canal_id);

      -- Marcadores por usuário (ex.: pilares padrão já criados).
      CREATE TABLE IF NOT EXISTS aln_user_flags (
        owner_email VARCHAR(255) NOT NULL,
        flag VARCHAR(60) NOT NULL,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        PRIMARY KEY (owner_email, flag)
      );

      -- Unificação: execução (metas/conquistas/habilidades/tarefas) pode servir a uma visão.
      -- identity_id vira opcional para registros criados numa visão ainda sem ID.
      ALTER TABLE aln_goals ADD COLUMN IF NOT EXISTS vision_id UUID REFERENCES aln_visions(id) ON DELETE SET NULL;
      ALTER TABLE aln_achievements ADD COLUMN IF NOT EXISTS vision_id UUID REFERENCES aln_visions(id) ON DELETE SET NULL;
      ALTER TABLE aln_skills ADD COLUMN IF NOT EXISTS vision_id UUID REFERENCES aln_visions(id) ON DELETE SET NULL;
      ALTER TABLE aln_tasks ADD COLUMN IF NOT EXISTS vision_id UUID REFERENCES aln_visions(id) ON DELETE SET NULL;
      ALTER TABLE aln_goals ALTER COLUMN identity_id DROP NOT NULL;
      ALTER TABLE aln_achievements ALTER COLUMN identity_id DROP NOT NULL;
      ALTER TABLE aln_skills ALTER COLUMN identity_id DROP NOT NULL;
      ALTER TABLE aln_tasks ALTER COLUMN identity_id DROP NOT NULL;
      CREATE INDEX IF NOT EXISTS idx_aln_goals_vision ON aln_goals(vision_id);
      CREATE INDEX IF NOT EXISTS idx_aln_achievements_vision ON aln_achievements(vision_id);
      CREATE INDEX IF NOT EXISTS idx_aln_skills_vision ON aln_skills(vision_id);
      CREATE INDEX IF NOT EXISTS idx_aln_tasks_vision ON aln_tasks(vision_id);

      -- Migração (idempotente: as linhas movidas saem de aln_vision_items).
      -- jornada → conquistas · processo → batalhas vitais · resultado → metas · skill → habilidades
      WITH moved AS (
        DELETE FROM aln_vision_items i USING aln_visions v
         WHERE i.vision_id = v.id AND i.secao = 'jornada'
        RETURNING i.vision_id, i.owner_email, i.texto, i.data, i.created_at, v.identity_id
      )
      INSERT INTO aln_achievements (identity_id, vision_id, owner_email, titulo, tipo, data, created_at)
      SELECT identity_id, vision_id, owner_email, texto, 'conquista', COALESCE(data, created_at::date), created_at
        FROM moved;
      WITH moved AS (
        DELETE FROM aln_vision_items i USING aln_visions v
         WHERE i.vision_id = v.id AND i.secao = 'processo'
        RETURNING i.vision_id, i.owner_email, i.texto, i.created_at, v.identity_id
      )
      INSERT INTO aln_tasks (identity_id, vision_id, owner_email, titulo, vital, diaria, created_at)
      SELECT identity_id, vision_id, owner_email, texto, TRUE, TRUE, created_at FROM moved;
      WITH moved AS (
        DELETE FROM aln_vision_items i USING aln_visions v
         WHERE i.vision_id = v.id AND i.secao = 'resultado'
        RETURNING i.vision_id, i.owner_email, i.texto, i.concluido, i.created_at, v.identity_id
      )
      INSERT INTO aln_goals (identity_id, vision_id, owner_email, titulo, progresso, atingida_em, created_at)
      SELECT identity_id, vision_id, owner_email, texto,
             CASE WHEN concluido THEN 100 ELSE 0 END,
             CASE WHEN concluido THEN created_at::date END, created_at
        FROM moved;
      WITH moved AS (
        DELETE FROM aln_vision_items i USING aln_visions v
         WHERE i.vision_id = v.id AND i.secao = 'skill'
        RETURNING i.vision_id, i.owner_email, i.texto, i.created_at, v.identity_id
      )
      INSERT INTO aln_skills (identity_id, vision_id, owner_email, nome, created_at)
      SELECT identity_id, vision_id, owner_email, texto, created_at FROM moved;
    `);
    console.log('[Alinhamento] Schema aln_* pronto.');
  } catch (err) {
    console.error('[Alinhamento] Erro ao criar schema:', err.message);
  }
})();

// ── Constantes ────────────────────────────────────────────────────────────────

// id_pessoal = quem eu quero ser · pilar = área da vida a sustentar · grande_sonho = meta marcante
const TIPOS = ['id_pessoal', 'pilar', 'grande_sonho'];

// Seções próprias da página da visão (o "porquê"). galeria guarda imagem (storage_id).
// Jornada/Processos/Resultados/Skills são registros compartilhados com o ID Pessoal
// (aln_achievements/aln_tasks/aln_goals/aln_skills com vision_id) — ver alinhamento_identidade_routes.js.
const SECOES = ['inspiracao', 'desafio', 'galeria'];

// DATE vira texto 'YYYY-MM-DD' no SELECT para não sofrer conversão de fuso no pg/toConvex.
export const VISION_COLS = `
  id, titulo, descricao_vivida, tipo, pilar, ativa, icone, capa_storage_id, galeria_storage_ids, pillar_id, identity_id,
  prioridade, categoria, objetivo_essencial, dream_id, para_quem, contribuicao_infinita, visao_infinita_id,
  (SELECT i.titulo FROM aln_identities i WHERE i.id = aln_visions.identity_id) AS identidade_titulo,
  (SELECT i.icone FROM aln_identities i WHERE i.id = aln_visions.identity_id) AS identidade_icone,
  (SELECT d.titulo FROM aln_visions d WHERE d.id = aln_visions.dream_id) AS sonho_titulo,
  (SELECT p.titulo FROM aln_pillars p WHERE p.id = aln_visions.pillar_id) AS pilar_titulo,
  (SELECT p.icone FROM aln_pillars p WHERE p.id = aln_visions.pillar_id) AS pilar_icone,
  data_insight::text AS data_insight, data_alvo::text AS data_alvo,
  data_conquista::text AS data_conquista, created_at, updated_at`;

const ITEM_COLS = `id, vision_id, secao, texto, concluido, data::text AS data, storage_id, created_at`;

export function fileUrl(req, storageId) {
  return storageId ? `${getBaseUrl(req)}/uploads/${storageId}` : null;
}

// ── Helpers de data (strings YYYY-MM-DD, calendário em America/Sao_Paulo) ─────

export function todayStr() {
  return new Date().toLocaleDateString('en-CA', { timeZone: 'America/Sao_Paulo' });
}

function diffDays(fromStr, toStr) {
  const [ay, am, ad] = fromStr.split('-').map(Number);
  const [by, bm, bd] = toStr.split('-').map(Number);
  return Math.round((Date.UTC(by, bm - 1, bd) - Date.UTC(ay, am - 1, ad)) / 86400000);
}

export function httpError(message, statusCode = 400) {
  const err = new Error(message);
  err.statusCode = statusCode;
  return err;
}

export async function requireOwner(req) {
  await schemaReady;
  const email = await getUserEmailFromRequest(req);
  if (!email) throw httpError('Não autorizado.', 401);
  return email.toLowerCase();
}

// ── Tempo de jornada (status derivado das datas) ──────────────────────────────

// Metas por visão (para o progresso dos grandes sonhos): Map vision_id → { total, atingidas, media }.
export async function sonhoAgg(owner) {
  const res = await alinhamentoPool.query(
    `SELECT vision_id,
            COUNT(*)::int AS total,
            COUNT(*) FILTER (WHERE atingida_em IS NOT NULL OR progresso >= 100)::int AS atingidas,
            ROUND(AVG(CASE WHEN atingida_em IS NOT NULL OR progresso >= 100 THEN 100 ELSE progresso END))::int AS media
       FROM aln_goals WHERE owner_email = $1 AND vision_id IS NOT NULL GROUP BY vision_id`,
    [owner]
  );
  return new Map(res.rows.map((r) => [r.vision_id, r]));
}

// Status e progresso de um grande sonho (progresso = média das metas; atingido = 100).
function sonhoStats(row, agg) {
  const a = agg?.get(row.id) || { total: 0, atingidas: 0, media: null };
  const conquistado = !!row.data_conquista;
  const media = a.total ? a.media : null;
  let status = '🌱 Não iniciado';
  if (conquistado) status = '🏆 Atingido';
  else if (row.ativa === false) status = '⏸️ Desativado';
  else if (!a.total) status = '⚪ Sem metas';
  else if (media >= 75) status = '🔥 Reta final';
  else if (media > 0) status = '🚀 Em andamento';
  return {
    totalMetas: a.total,
    metasAtingidas: a.atingidas,
    mediaMetas: media,
    progresso: conquistado ? 100 : media || 0,
    status,
  };
}

export function decorate(row, today, req, agg = null) {
  const conquistada = !!row.data_conquista;
  const fim = conquistada ? row.data_conquista : today;
  const tempoJornadaDias = Math.max(diffDays(row.data_insight, fim), 0);
  const diasParaAlvo = row.data_alvo && !conquistada ? diffDays(today, row.data_alvo) : null;

  let progressoPct = null;
  if (conquistada) {
    progressoPct = 100;
  } else if (row.data_alvo) {
    const total = diffDays(row.data_insight, row.data_alvo);
    progressoPct = total <= 0 ? 100 : Math.min(Math.round((tempoJornadaDias / total) * 100), 100);
  }

  let statusJornada;
  if (conquistada) statusJornada = 'conquistada';
  else if (!row.ativa) statusJornada = 'pausada';
  else if (!row.data_alvo) statusJornada = 'sem_prazo';
  else if (diasParaAlvo < 0) statusJornada = 'atrasada';
  else if (progressoPct >= 75) statusJornada = 'reta_final';
  else statusJornada = 'em_jornada';

  const galeriaRaw = row.galeria_storage_ids;
  let galeriaIds = [];
  if (Array.isArray(galeriaRaw)) {
    galeriaIds = galeriaRaw;
  } else if (typeof galeriaRaw === 'string') {
    try { galeriaIds = JSON.parse(galeriaRaw); } catch (_) { galeriaIds = []; }
  }
  const galeriaUrls = (galeriaIds || []).map((id) => fileUrl(req, id)).filter(Boolean);
  const capaUrl = fileUrl(req, row.capa_storage_id);
  const imagensUrls = [];
  if (capaUrl) imagensUrls.push(capaUrl);
  for (const u of galeriaUrls) {
    if (!imagensUrls.includes(u)) imagensUrls.push(u);
  }

  return {
    ...toConvex(row),
    capaUrl,
    galeriaStorageIds: galeriaIds,
    galeriaUrls,
    imagensUrls,
    conquistada,
    tempoJornadaDias,
    diasParaAlvo,
    progressoPct,
    statusJornada,
    sonho: row.tipo === 'grande_sonho' && agg ? sonhoStats(row, agg) : null,
  };
}

const DATE_RE = /^\d{4}-\d{2}-\d{2}$/;

export function optionalDate(value, label) {
  if (value === null || value === undefined || value === '') return null;
  if (!DATE_RE.test(value)) throw httpError(`${label} inválida (AAAA-MM-DD).`);
  return value;
}

// Normaliza e valida o payload de criação/edição (edição aceita campos parciais).
function normalizeInput(args, current = null, today = todayStr()) {
  const pick = (key, fallback) => (args[key] !== undefined ? args[key] : fallback);

  const titulo = String(pick('titulo', current?.titulo) || '').trim();
  if (!titulo) throw httpError('Descreva a visão.');

  const tipo = pick('tipo', current?.tipo) || 'id_pessoal';
  if (!TIPOS.includes(tipo)) throw httpError('Tipo de visão inválido.');

  const pilar = String(pick('pilar', current?.pilar) || '').trim() || null;
  const pillarId = pick('pillarId', current?.pillar_id) || null;
  const dreamId = pick('dreamId', current?.dream_id) || null;
  const prioridade = pick('prioridade', current?.prioridade) || null;
  if (prioridade && !['alta', 'media', 'baixa'].includes(prioridade)) throw httpError('Prioridade inválida.');

  const dataInsight = optionalDate(pick('dataInsight', current?.data_insight), 'Data de insight') || today;
  const dataAlvo = optionalDate(pick('dataAlvo', current?.data_alvo), 'Data alvo');
  const dataConquista = optionalDate(pick('dataConquista', current?.data_conquista), 'Data de conquista');

  if (dataAlvo && dataAlvo < dataInsight) throw httpError('A data alvo não pode ser antes da data de insight.');
  if (dataConquista && dataConquista < dataInsight) {
    throw httpError('A data de conquista não pode ser antes da data de insight.');
  }
  if (dataConquista && dataConquista > today) throw httpError('A data de conquista não pode estar no futuro.');

  let galeriaStorageIds = pick('galeriaStorageIds', current?.galeria_storage_ids);
  if (typeof galeriaStorageIds === 'string') {
    try { galeriaStorageIds = JSON.parse(galeriaStorageIds); } catch (_) { galeriaStorageIds = []; }
  }
  if (!Array.isArray(galeriaStorageIds)) galeriaStorageIds = [];
  let capaStorageId = pick('capaStorageId', current?.capa_storage_id) || null;
  if (!capaStorageId && galeriaStorageIds.length > 0) {
    capaStorageId = galeriaStorageIds[0];
  }
  if (capaStorageId && !galeriaStorageIds.includes(capaStorageId)) {
    galeriaStorageIds = [capaStorageId, ...galeriaStorageIds];
  }

  return {
    titulo,
    icone: String(pick('icone', current?.icone) || '').trim().slice(0, 16) || null,
    capaStorageId,
    galeriaStorageIds,
    descricaoVivida: String(pick('descricaoVivida', current?.descricao_vivida) || '').trim() || null,
    tipo,
    pilar,
    pillarId,
    dreamId: tipo === 'grande_sonho' ? null : dreamId, // sonho não serve a outro sonho
    prioridade,
    categoria: String(pick('categoria', current?.categoria) || '').trim().slice(0, 60) || null,
    objetivoEssencial: String(pick('objetivoEssencial', current?.objetivo_essencial) || '').trim() || null,
    paraQuem: String(pick('paraQuem', current?.para_quem) || '').trim() || null,
    contribuicaoInfinita: String(pick('contribuicaoInfinita', current?.contribuicao_infinita) || '').trim() || null,
    visaoInfinitaId: pick('visaoInfinitaId', current?.visao_infinita_id) || null,
    ativa: pick('ativa', current?.ativa ?? true) !== false,
    dataInsight,
    dataAlvo,
    dataConquista,
  };
}

// Alinhamento: limite de grandes sonhos ativos (não conquistados).
export const MAX_SONHOS_ATIVOS = 50;
const sonhoAtivo = (v) => v.tipo === 'grande_sonho' && v.ativa !== false && !v.dataConquista;
async function assertLimiteSonhos(owner, exceto = null) {
  const r = await alinhamentoPool.query(
    `SELECT COUNT(*)::int AS n FROM aln_visions
      WHERE owner_email = $1 AND tipo = 'grande_sonho' AND ativa AND data_conquista IS NULL AND id IS DISTINCT FROM $2`,
    [owner, exceto]
  );
  if (r.rows[0].n >= MAX_SONHOS_ATIVOS) {
    throw httpError(
      `Limite de ${MAX_SONHOS_ATIVOS} grandes sonhos ativos. Conquiste, pause ou mande um para a Lista do Não antes — foco é escolher.`
    );
  }
}

async function assertVisaoInfinita(owner, id) {
  if (!id) return;
  const r = await alinhamentoPool.query('SELECT 1 FROM aln_visoes_infinitas WHERE id = $1 AND owner_email = $2', [id, owner]);
  if (!r.rows[0]) throw httpError('Visão infinita não encontrada.', 404);
}

async function assertPillar(owner, pillarId) {
  if (!pillarId) return;
  const res = await alinhamentoPool.query('SELECT 1 FROM aln_pillars WHERE id = $1 AND owner_email = $2', [
    pillarId,
    owner,
  ]);
  if (!res.rows[0]) throw httpError('Pilar não encontrado.', 404);
}

// O sonho conectado precisa ser um grande sonho do mesmo dono (e não a própria visão).
async function assertDream(owner, dreamId, selfId = null) {
  if (!dreamId) return;
  if (dreamId === selfId) throw httpError('Uma visão não pode servir a si mesma.');
  const res = await alinhamentoPool.query(
    `SELECT 1 FROM aln_visions WHERE id = $1 AND owner_email = $2 AND tipo = 'grande_sonho'`,
    [dreamId, owner]
  );
  if (!res.rows[0]) throw httpError('Grande sonho não encontrado.', 404);
}

async function loadVision(owner, id) {
  if (!id) throw httpError('Visão não informada.');
  const res = await alinhamentoPool.query(
    `SELECT ${VISION_COLS} FROM aln_visions WHERE id = $1 AND owner_email = $2 LIMIT 1`,
    [id, owner]
  );
  if (!res.rows[0]) throw httpError('Visão não encontrada.', 404);
  return res.rows[0];
}

// ── Queries ──────────────────────────────────────────────────────────────────

export const alinhamentoQueries = {
  'alinhamento:getUserContext': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) return { isAuthenticated: false };
    return {
      isAuthenticated: true,
      user: { _id: email, email, name: email.split('@')[0], role: 'alinhamento_admin' },
    };
  },

  // Vision board completo + resumo da jornada (um round-trip para a home).
  'alinhamento:listVisoes': async (req, args) => {
    const owner = await requireOwner(req);
    const today = todayStr();
    const res = await alinhamentoPool.query(
      `SELECT ${VISION_COLS} FROM aln_visions WHERE owner_email = $1
        ORDER BY data_conquista DESC NULLS FIRST, ativa DESC, data_alvo ASC NULLS LAST, created_at ASC`,
      [owner]
    );
    const agg = await sonhoAgg(owner);
    const visoes = res.rows.map((row) => decorate(row, today, req, agg));

    const conquistas = visoes.filter((v) => v.conquistada);
    const emJornada = visoes.filter((v) => !v.conquistada && v.ativa);
    const porPilarMap = new Map();
    for (const v of visoes) {
      if (!v.pilarTitulo) continue;
      porPilarMap.set(v.pilarTitulo, (porPilarMap.get(v.pilarTitulo) || 0) + 1);
    }

    const resumo = {
      total: visoes.length,
      ativas: emJornada.length,
      conquistas: conquistas.length,
      atrasadas: emJornada.filter((v) => v.statusJornada === 'atrasada').length,
      porTipo: Object.fromEntries(TIPOS.map((t) => [t, visoes.filter((v) => v.tipo === t && !v.conquistada).length])),
      porPilar: [...porPilarMap.entries()]
        .map(([pilar, total]) => ({ pilar, total }))
        .sort((a, b) => b.total - a.total),
      tempoMedioConquistaDias: conquistas.length
        ? Math.round(conquistas.reduce((acc, v) => acc + v.tempoJornadaDias, 0) / conquistas.length)
        : null,
      jornadaMaisLongaDias: emJornada.reduce((max, v) => Math.max(max, v.tempoJornadaDias), 0),
    };

    return { visoes, resumo, hoje: today };
  },

  // Visão + itens de todas as seções da página (o app agrupa por `secao`).
  'alinhamento:getVisao': async (req, args) => {
    const owner = await requireOwner(req);
    const row = await loadVision(owner, args.id);
    const itens = await alinhamentoPool.query(
      `SELECT ${ITEM_COLS} FROM aln_vision_items WHERE vision_id = $1 ORDER BY created_at ASC`,
      [row.id]
    );
    return {
      visao: decorate(row, todayStr(), req, await sonhoAgg(owner)),
      itens: itens.rows.map((i) => ({ ...toConvex(i), url: fileUrl(req, i.storage_id) })),
    };
  },
};

// ── Mutations ────────────────────────────────────────────────────────────────

export const alinhamentoMutations = {
  'alinhamento:createVisao': async (req, args) => {
    const owner = await requireOwner(req);
    const v = normalizeInput(args);
    await assertPillar(owner, v.pillarId);
    await assertDream(owner, v.dreamId);
    if (sonhoAtivo(v)) await assertLimiteSonhos(owner);
    await assertVisaoInfinita(owner, v.visaoInfinitaId);
    const res = await alinhamentoPool.query(
      `INSERT INTO aln_visions (owner_email, titulo, descricao_vivida, tipo, pilar, ativa, data_insight, data_alvo,
         data_conquista, icone, capa_storage_id, galeria_storage_ids, pillar_id, dream_id, prioridade, categoria, objetivo_essencial, para_quem,
         contribuicao_infinita, visao_infinita_id)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12::jsonb,$13,$14,$15,$16,$17,$18,$19,$20) RETURNING id`,
      [owner, v.titulo, v.descricaoVivida, v.tipo, v.pilar, v.ativa, v.dataInsight, v.dataAlvo, v.dataConquista,
        v.icone, v.capaStorageId, JSON.stringify(v.galeriaStorageIds || []), v.pillarId, v.dreamId, v.prioridade, v.categoria, v.objetivoEssencial, v.paraQuem,
        v.contribuicaoInfinita, v.visaoInfinitaId]
    );
    return { _id: res.rows[0].id };
  },

  // Aceita campos parciais: ex. { id, ativa: false } ou { id, dataConquista: '2026-10-02' }.
  'alinhamento:updateVisao': async (req, args) => {
    const owner = await requireOwner(req);
    const current = await loadVision(owner, args.id);
    const v = normalizeInput(args, current);
    if (v.pillarId !== current.pillar_id) await assertPillar(owner, v.pillarId);
    if (v.dreamId !== current.dream_id) await assertDream(owner, v.dreamId, current.id);
    const eraAtivo = sonhoAtivo({ tipo: current.tipo, ativa: current.ativa, dataConquista: current.data_conquista });
    if (sonhoAtivo(v) && !eraAtivo) await assertLimiteSonhos(owner, current.id);
    if (v.visaoInfinitaId !== current.visao_infinita_id) await assertVisaoInfinita(owner, v.visaoInfinitaId);
    await alinhamentoPool.query(
      `UPDATE aln_visions SET
         titulo = $1, descricao_vivida = $2, tipo = $3, pilar = $4, ativa = $5,
         data_insight = $6, data_alvo = $7, data_conquista = $8, icone = $9, capa_storage_id = $10,
         galeria_storage_ids = $11::jsonb, pillar_id = $12, dream_id = $13, prioridade = $14,
         categoria = $15, objetivo_essencial = $16, para_quem = $17, contribuicao_infinita = $18,
         visao_infinita_id = $19, updated_at = NOW()
       WHERE id = $20 AND owner_email = $21`,
      [v.titulo, v.descricaoVivida, v.tipo, v.pilar, v.ativa, v.dataInsight, v.dataAlvo, v.dataConquista,
        v.icone, v.capaStorageId, JSON.stringify(v.galeriaStorageIds || []), v.pillarId, v.dreamId, v.prioridade, v.categoria, v.objetivoEssencial,
        v.paraQuem, v.contribuicaoInfinita, v.visaoInfinitaId, current.id, owner]
    );
    return { _id: current.id };
  },

  'alinhamento:removeVisao': async (req, args) => {
    const owner = await requireOwner(req);
    const res = await alinhamentoPool.query(
      'DELETE FROM aln_visions WHERE id = $1 AND owner_email = $2 RETURNING id',
      [args.id, owner]
    );
    if (!res.rows[0]) throw httpError('Visão não encontrada.', 404);
    return { success: true };
  },

  // ── Itens da página da visão ──
  'alinhamento:addItem': async (req, args) => {
    const owner = await requireOwner(req);
    const vision = await loadVision(owner, args.visionId);
    const secao = args.secao;
    if (!SECOES.includes(secao)) throw httpError('Seção inválida.');

    const texto = String(args.texto || '').trim() || null;
    const storageId = args.storageId || null;
    if (secao === 'galeria' && !storageId) throw httpError('Envie uma imagem.');
    if (secao !== 'galeria' && !texto) throw httpError('Escreva o item.');
    // Conquistas da jornada sempre têm data (padrão: hoje).
    const data = optionalDate(args.data, 'Data') || (secao === 'jornada' ? todayStr() : null);

    const res = await alinhamentoPool.query(
      `INSERT INTO aln_vision_items (vision_id, owner_email, secao, texto, data, storage_id)
       VALUES ($1,$2,$3,$4,$5,$6) RETURNING ${ITEM_COLS}`,
      [vision.id, owner, secao, texto, data, storageId]
    );
    const item = res.rows[0];
    return { ...toConvex(item), url: fileUrl(req, item.storage_id) };
  },

  // Campos parciais: { id, texto?, concluido?, data? }.
  'alinhamento:updateItem': async (req, args) => {
    const owner = await requireOwner(req);
    const curRes = await alinhamentoPool.query(
      `SELECT ${ITEM_COLS} FROM aln_vision_items WHERE id = $1 AND owner_email = $2 LIMIT 1`,
      [args.id, owner]
    );
    const cur = curRes.rows[0];
    if (!cur) throw httpError('Item não encontrado.', 404);

    const texto = args.texto !== undefined ? (String(args.texto || '').trim() || null) : cur.texto;
    if (cur.secao !== 'galeria' && !texto) throw httpError('Escreva o item.');
    const concluido = args.concluido !== undefined ? !!args.concluido : cur.concluido;
    const data = args.data !== undefined ? optionalDate(args.data, 'Data') : cur.data;

    await alinhamentoPool.query(
      'UPDATE aln_vision_items SET texto = $1, concluido = $2, data = $3 WHERE id = $4',
      [texto, concluido, data, cur.id]
    );
    return { _id: cur.id };
  },

  'alinhamento:removeItem': async (req, args) => {
    const owner = await requireOwner(req);
    const res = await alinhamentoPool.query(
      'DELETE FROM aln_vision_items WHERE id = $1 AND owner_email = $2 RETURNING id',
      [args.id, owner]
    );
    if (!res.rows[0]) throw httpError('Item não encontrado.', 404);
    return { success: true };
  },
};
