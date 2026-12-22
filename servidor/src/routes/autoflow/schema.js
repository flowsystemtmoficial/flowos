import { autoPool } from '../../db_auto.js';

// ── Bootstrap de schema (idempotente, mesmo padrão do fit_*/gt_*) ─────────────
(async () => {
  try {
    await autoPool.query('CREATE EXTENSION IF NOT EXISTS "uuid-ossp"');

    await autoPool.query(`
      CREATE TABLE IF NOT EXISTS auto_agencies (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        name VARCHAR(255) NOT NULL,
        slug VARCHAR(100) UNIQUE NOT NULL,
        owner_name VARCHAR(255),
        phone VARCHAR(20),
        whatsapp VARCHAR(20),
        description TEXT,
        logo_url VARCHAR(512),
        primary_color VARCHAR(7) DEFAULT '#0EA5E9',
        secondary_color VARCHAR(7),
        address VARCHAR(255),
        email VARCHAR(255),
        instagram VARCHAR(255),
        status VARCHAR(20) DEFAULT 'active',
        created_at TIMESTAMPTZ DEFAULT NOW()
      );

      CREATE TABLE IF NOT EXISTS auto_users (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        token_identifier VARCHAR(512) UNIQUE,
        name VARCHAR(255) NOT NULL,
        email VARCHAR(255) UNIQUE NOT NULL,
        role VARCHAR(50) DEFAULT 'employee',
        agency_id UUID REFERENCES auto_agencies(id) ON DELETE SET NULL,
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_auto_users_agency ON auto_users(agency_id);

      CREATE TABLE IF NOT EXISTS auto_vehicles (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        agency_id UUID NOT NULL REFERENCES auto_agencies(id) ON DELETE CASCADE,
        name VARCHAR(255) NOT NULL,
        vehicle_type VARCHAR(20) DEFAULT 'car',
        plate_or_chassis VARCHAR(50),
        source_type VARCHAR(50),
        source_name VARCHAR(255),
        purchase_date DATE,
        sale_date DATE,
        fipe_value NUMERIC(12,2),
        fipe_brand_code VARCHAR(20),
        fipe_model_code VARCHAR(20),
        fipe_year_code VARCHAR(20),
        sale_price NUMERIC(12,2),
        status VARCHAR(20) DEFAULT 'stock',
        notes TEXT,
        photo_storage_id VARCHAR(255),
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_auto_vehicles_agency ON auto_vehicles(agency_id);
      CREATE INDEX IF NOT EXISTS idx_auto_vehicles_agency_status ON auto_vehicles(agency_id, status);

      CREATE TABLE IF NOT EXISTS auto_vehicle_cost_items (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        vehicle_id UUID NOT NULL REFERENCES auto_vehicles(id) ON DELETE CASCADE,
        agency_id UUID NOT NULL REFERENCES auto_agencies(id) ON DELETE CASCADE,
        category VARCHAR(50),
        description VARCHAR(255),
        amount NUMERIC(12,2) NOT NULL,
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_auto_cost_items_vehicle ON auto_vehicle_cost_items(vehicle_id);

      CREATE TABLE IF NOT EXISTS auto_vehicle_model_photos (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        vehicle_type VARCHAR(20) NOT NULL,
        fipe_brand_code VARCHAR(20) NOT NULL,
        fipe_model_code VARCHAR(20) NOT NULL,
        display_name VARCHAR(255),
        photo_storage_id VARCHAR(255),
        uploaded_by_agency_id UUID,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW(),
        UNIQUE (vehicle_type, fipe_brand_code, fipe_model_code)
      );

      CREATE TABLE IF NOT EXISTS auto_clients (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        agency_id UUID NOT NULL REFERENCES auto_agencies(id) ON DELETE CASCADE,
        name VARCHAR(255) NOT NULL,
        email VARCHAR(255),
        phone VARCHAR(20),
        cpf VARCHAR(14),
        notes TEXT,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_auto_clients_agency ON auto_clients(agency_id);

      CREATE TABLE IF NOT EXISTS auto_vehicle_sales (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        agency_id UUID NOT NULL REFERENCES auto_agencies(id) ON DELETE CASCADE,
        vehicle_id UUID NOT NULL REFERENCES auto_vehicles(id),
        client_id UUID NOT NULL REFERENCES auto_clients(id),
        total_amount NUMERIC(12,2) NOT NULL,
        down_payment NUMERIC(12,2) DEFAULT 0,
        installment_count INT NOT NULL DEFAULT 1,
        first_due_date DATE NOT NULL,
        status VARCHAR(20) DEFAULT 'active',
        notes TEXT,
        sale_date DATE DEFAULT CURRENT_DATE,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_auto_sales_agency ON auto_vehicle_sales(agency_id);

      CREATE TABLE IF NOT EXISTS auto_vehicle_installments (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        sale_id UUID NOT NULL REFERENCES auto_vehicle_sales(id) ON DELETE CASCADE,
        agency_id UUID NOT NULL REFERENCES auto_agencies(id) ON DELETE CASCADE,
        vehicle_id UUID NOT NULL,
        client_id UUID NOT NULL,
        installment_number INT NOT NULL,
        due_date DATE NOT NULL,
        expected_amount NUMERIC(12,2) NOT NULL,
        paid_amount NUMERIC(12,2) DEFAULT 0,
        status VARCHAR(20) DEFAULT 'pending',
        payment_method VARCHAR(30),
        paid_at TIMESTAMPTZ,
        payment_proof_storage_id VARCHAR(255),
        due_reminder_sent_for VARCHAR(20),
        notes TEXT,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_auto_installments_agency_due ON auto_vehicle_installments(agency_id, due_date);
      CREATE INDEX IF NOT EXISTS idx_auto_installments_due ON auto_vehicle_installments(due_date);
      CREATE INDEX IF NOT EXISTS idx_auto_installments_sale ON auto_vehicle_installments(sale_id);

      CREATE TABLE IF NOT EXISTS auto_invitations (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        email VARCHAR(255) NOT NULL,
        token VARCHAR(255) UNIQUE NOT NULL,
        role VARCHAR(50) DEFAULT 'employee',
        agency_id UUID NOT NULL REFERENCES auto_agencies(id) ON DELETE CASCADE,
        status VARCHAR(20) DEFAULT 'pending',
        expires_at TIMESTAMPTZ,
        created_at TIMESTAMPTZ DEFAULT NOW()
      );

      CREATE TABLE IF NOT EXISTS auto_notifications (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        user_email VARCHAR(255) NOT NULL,
        agency_id UUID,
        title VARCHAR(255) NOT NULL,
        message TEXT,
        type VARCHAR(20) DEFAULT 'info',
        status VARCHAR(20) DEFAULT 'unread',
        link VARCHAR(512),
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_auto_notifications_email ON auto_notifications(user_email);

      CREATE TABLE IF NOT EXISTS auto_infinitypay_accounts (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        agency_id UUID UNIQUE NOT NULL REFERENCES auto_agencies(id) ON DELETE CASCADE,
        status VARCHAR(20) DEFAULT 'disconnected',
        handle VARCHAR(255),
        api_key VARCHAR(255),
        due_reminders_enabled BOOLEAN DEFAULT true,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );

      CREATE TABLE IF NOT EXISTS auto_payment_charges (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        agency_id UUID NOT NULL REFERENCES auto_agencies(id) ON DELETE CASCADE,
        installment_id UUID REFERENCES auto_vehicle_installments(id) ON DELETE CASCADE,
        amount NUMERIC(12,2) NOT NULL,
        currency VARCHAR(3) DEFAULT 'BRL',
        status VARCHAR(20) DEFAULT 'created',
        provider_invoice_slug VARCHAR(255),
        checkout_url VARCHAR(512),
        receipt_url VARCHAR(512),
        capture_method VARCHAR(20),
        paid_amount NUMERIC(12,2),
        paid_at TIMESTAMPTZ,
        expires_at TIMESTAMPTZ,
        raw_last_event JSONB,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_auto_charges_installment ON auto_payment_charges(installment_id);

      CREATE TABLE IF NOT EXISTS auto_payment_webhook_events (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        provider VARCHAR(30) DEFAULT 'infinitypay',
        event_id VARCHAR(255) UNIQUE,
        received_at TIMESTAMPTZ DEFAULT NOW(),
        processed_at TIMESTAMPTZ,
        status VARCHAR(20) DEFAULT 'received',
        raw JSONB
      );
    `);

    // Mudanças aditivas (ou que afrouxam restrição) sobre instalações existentes.
    await autoPool.query(`
      ALTER TABLE auto_agencies ADD COLUMN IF NOT EXISTS banner_url VARCHAR(512);
      ALTER TABLE auto_agencies ADD COLUMN IF NOT EXISTS onboarding_done BOOLEAN DEFAULT false;
      ALTER TABLE auto_users ADD COLUMN IF NOT EXISTS avatar_url VARCHAR(512);
      ALTER TABLE auto_clients ADD COLUMN IF NOT EXISTS type VARCHAR(20) DEFAULT 'buyer';
      ALTER TABLE auto_invitations ADD COLUMN IF NOT EXISTS phone VARCHAR(20);
      ALTER TABLE auto_payment_charges ADD COLUMN IF NOT EXISTS order_nsu VARCHAR(255);
      CREATE UNIQUE INDEX IF NOT EXISTS idx_auto_charges_order_nsu ON auto_payment_charges(order_nsu);
      CREATE TABLE IF NOT EXISTS auto_usage_days (
        agency_id UUID NOT NULL REFERENCES auto_agencies(id) ON DELETE CASCADE,
        dia DATE NOT NULL,
        PRIMARY KEY (agency_id, dia)
      );
    `);

    // Excluir um veículo vendido mantém o contrato (aparece como "Veículo removido").
    await autoPool.query(`
      DO $$
      BEGIN
        IF EXISTS (SELECT 1 FROM pg_constraint
                   WHERE conname = 'auto_vehicle_sales_vehicle_id_fkey' AND confdeltype <> 'n') THEN
          ALTER TABLE auto_vehicle_sales ALTER COLUMN vehicle_id DROP NOT NULL;
          ALTER TABLE auto_vehicle_sales DROP CONSTRAINT auto_vehicle_sales_vehicle_id_fkey;
          ALTER TABLE auto_vehicle_sales ADD CONSTRAINT auto_vehicle_sales_vehicle_id_fkey
            FOREIGN KEY (vehicle_id) REFERENCES auto_vehicles(id) ON DELETE SET NULL;
        END IF;
      END $$;
    `);

    console.log('[AutoFlow] Schema verificado/criado em db_autoflow.');
  } catch (err) {
    console.error('[AutoFlow] Erro ao garantir schema:', err.message);
  }
})();
