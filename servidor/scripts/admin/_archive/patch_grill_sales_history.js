#!/usr/bin/env node
const fs = require('fs');
const path = require('path');

const target = path.join(__dirname, '../../src/routes/grill_pdv_routes.js');
let src = fs.readFileSync(target, 'utf8');

if (src.includes("'grill:sales:list'")) {
  console.log('OK: already patched');
  process.exit(0);
}

const listBlock = [
  "  'grill:sales:list': async (req, args) => {",
  "    const grillUser = await getGrillUserFromRequest(req);",
  "    const orgSlug = requireOrg(grillUser);",
  "    await ensureGrillPdvSchema();",
  "    const days = Math.min(Number(args?.days) || 30, 90);",
  "    const modality = args?.modality || null;",
  "    const status = args?.status || null;",
  "    const limit = Math.min(Number(args?.limit) || 100, 200);",
  "    const params = [orgSlug, days];",
  "    let where = `organization_slug = $1 AND created_at >= NOW() - ($2 || ' days')::interval`;",
  "    if (modality) {",
  "      params.push(modality);",
  "      where += ` AND modality = $${params.length}`;",
  "    }",
  "    if (status) {",
  "      params.push(status);",
  "      where += ` AND status = $${params.length}`;",
  "    }",
  "    params.push(limit);",
  "    const { rows } = await grillPool.query(",
  "      `SELECT * FROM grill_sales WHERE ${where} ORDER BY created_at DESC LIMIT $${params.length}`,",
  "      params",
  "    );",
  "    return rows.map((r) => ({",
  "      ...toConvex(r),",
  "      tableNumber: r.table_number,",
  "      comandaNumber: r.comanda_number,",
  "      subtotal: Number(r.subtotal) || 0,",
  "      serviceFee: Number(r.service_fee) || 0,",
  "      discount: Number(r.discount) || 0,",
  "      total: Number(r.total) || 0,",
  "      createdAt: r.created_at ? new Date(r.created_at).getTime() : null,",
  "    }));",
  "  },",
  "",
  "  'grill:sales:get': async (req, args) => {",
  "    const grillUser = await getGrillUserFromRequest(req);",
  "    const orgSlug = requireOrg(grillUser);",
  "    await ensureGrillPdvSchema();",
  "    const saleId = args?.saleId || args?.id;",
  "    if (!saleId) throw new Error('saleId obrigatório');",
  "    const saleRes = await grillPool.query(",
  "      'SELECT * FROM grill_sales WHERE id = $1 AND organization_slug = $2 LIMIT 1',",
  "      [saleId, orgSlug]",
  "    );",
  "    if (saleRes.rows.length === 0) throw new Error('Venda não encontrada');",
  "    const sale = saleRes.rows[0];",
  "    const itemsRes = await grillPool.query(",
  "      'SELECT * FROM grill_sale_items WHERE sale_id = $1 ORDER BY created_at ASC',",
  "      [saleId]",
  "    );",
  "    return {",
  "      ...toConvex(sale),",
  "      tableNumber: sale.table_number,",
  "      comandaNumber: sale.comanda_number,",
  "      subtotal: Number(sale.subtotal) || 0,",
  "      serviceFee: Number(sale.service_fee) || 0,",
  "      discount: Number(sale.discount) || 0,",
  "      total: Number(sale.total) || 0,",
  "      createdAt: sale.created_at ? new Date(sale.created_at).getTime() : null,",
  "      items: itemsRes.rows.map((i) => ({",
  "        ...toConvex(i),",
  "        productName: i.product_name,",
  "        quantity: Number(i.quantity) || 1,",
  "        unitPrice: Number(i.unit_price) || 0,",
  "        unitCost: Number(i.unit_cost) || 0,",
  "        menuItemId: i.menu_item_id,",
  "      })),",
  "    };",
  "  },",
  "",
].join('\n');

const updateBlock = [
  "  'grill:sales:update': async (req, args) => {",
  "    const grillUser = await getGrillUserFromRequest(req);",
  "    const orgSlug = requireOrg(grillUser);",
  "    await ensureGrillPdvSchema();",
  "    const saleId = args?.saleId || args?.id;",
  "    if (!saleId) throw new Error('saleId obrigatório');",
  "    const saleRes = await grillPool.query(",
  "      'SELECT * FROM grill_sales WHERE id = $1 AND organization_slug = $2 LIMIT 1',",
  "      [saleId, orgSlug]",
  "    );",
  "    if (saleRes.rows.length === 0) throw new Error('Venda não encontrada');",
  "    const sale = saleRes.rows[0];",
  "    if (sale.status === 'cancelled') throw new Error('Venda cancelada não pode ser editada');",
  "    const items = Array.isArray(args?.items) ? args.items : null;",
  "    let subtotal = Number(sale.subtotal) || 0;",
  "    if (items) {",
  "      await grillPool.query('DELETE FROM grill_sale_items WHERE sale_id = $1', [saleId]);",
  "      subtotal = 0;",
  "      for (const item of items) {",
  "        const qty = Math.max(1, Number(item.quantity ?? item.qtd) || 1);",
  "        const unitPrice = Number(item.unitPrice ?? item.preco) || 0;",
  "        const productName = item.productName || item.nome || 'Item';",
  "        subtotal += qty * unitPrice;",
  "        await grillPool.query(",
  "          `INSERT INTO grill_sale_items (sale_id, menu_item_id, product_name, quantity, unit_price, unit_cost, observation) VALUES ($1,$2,$3,$4,$5,$6,$7)`,",
  "          [saleId, item.menuItemId || item.id || null, productName, qty, unitPrice, Number(item.unitCost ?? item.custo) || 0, item.observation || item.observacao || null]",
  "        );",
  "      }",
  "    }",
  "    const serviceFee = args?.serviceFee != null ? Number(args.serviceFee) || 0 : Number(sale.service_fee) || 0;",
  "    const discount = args?.discount != null ? Number(args.discount) || 0 : Number(sale.discount) || 0;",
  "    const total = Math.max(0, subtotal + serviceFee - discount);",
  "    const oldTotal = Number(sale.total) || 0;",
  "    const paymentMethodId = args?.paymentMethodId !== undefined ? args.paymentMethodId : sale.payment_method_id;",
  "    const paymentMethodName = args?.paymentMethodName !== undefined ? args.paymentMethodName : sale.payment_method_name;",
  "    const paymentType = args?.paymentType !== undefined ? args.paymentType : sale.payment_type;",
  "    const notes = args?.notes !== undefined ? args.notes : sale.notes;",
  "    const isOnCredit = args?.isOnCredit != null ? !!args.isOnCredit : (paymentType === 'credit_account' || !!sale.is_on_credit);",
  "    await grillPool.query(",
  "      `UPDATE grill_sales SET subtotal=$1, service_fee=$2, discount=$3, total=$4, payment_method_id=$5, payment_method_name=$6, payment_type=$7, is_on_credit=$8, notes=$9 WHERE id=$10`,",
  "      [subtotal, serviceFee, discount, total, paymentMethodId || null, paymentMethodName || null, paymentType || null, isOnCredit, notes || null, saleId]",
  "    );",
  "    const delta = total - oldTotal;",
  "    if (delta !== 0 && sale.caixa_id && !sale.is_on_credit && !isOnCredit) {",
  "      await grillPool.query('UPDATE grill_caixas SET current_balance = current_balance + $1 WHERE id = $2', [delta, sale.caixa_id]);",
  "      await grillPool.query(",
  "        `INSERT INTO grill_caixa_movements (organization_slug, caixa_id, movement_type, amount, description, sale_id, created_by) VALUES ($1,$2,$3,$4,$5,$6,$7)`,",
  "        [orgSlug, sale.caixa_id, delta >= 0 ? 'ajuste_venda' : 'estorno', Math.abs(delta), `Ajuste venda ${sale.modality || ''}`.trim(), saleId, grillUser.email]",
  "      );",
  "    }",
  "    return { success: true, saleId, total, subtotal, serviceFee, discount };",
  "  },",
  "",
].join('\n');

const anchorList = "  'grill:deliveryIntegrations:list':";
if (!src.includes(anchorList)) {
  console.error('missing deliveryIntegrations anchor');
  process.exit(1);
}
src = src.replace(anchorList, listBlock + anchorList);

const anchorStock = "  'grill:stock:adjust':";
if (!src.includes(anchorStock)) {
  console.error('missing stock:adjust anchor');
  process.exit(1);
}
src = src.replace(anchorStock, updateBlock + anchorStock);

fs.writeFileSync(target, src);
console.log('Patched OK');
