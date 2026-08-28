#!/usr/bin/env python3
"""Patch fitflow_routes.js on VPS with OPEM public data helpers and query."""

from pathlib import Path

TARGET = Path("/root/servidor_tcp/src/routes/fitflow_routes.js")

HELPERS = r'''
async function resolveOpemEvent() {
  const eventRes = await fitflowPool.query(
    `SELECT id, organization_id, price_cents, title, starts_at, ends_at
     FROM fit_events WHERE title ILIKE '%OPEM ITAPIPOCA%' LIMIT 1`
  );
  return eventRes.rows[0] || null;
}

function mapPriceLotRow(r) {
  return {
    _id: r.id,
    eventId: r.event_id,
    name: r.name,
    priceCents: r.price_cents,
    sortOrder: r.sort_order,
    maxRegistrations: r.max_registrations,
    assignedCount: r.assigned_count || 0,
    status: r.status,
    opensAt: r.opens_at != null ? Number(r.opens_at) : null,
    closesAt: r.closes_at != null ? Number(r.closes_at) : null,
  };
}

function computeLotAvailability(lot, now = Date.now()) {
  const opensAt = lot.opensAt ?? lot.opens_at;
  const closesAt = lot.closesAt ?? lot.closes_at;
  const maxReg = lot.maxRegistrations ?? lot.max_registrations;
  const assigned = lot.assignedCount ?? lot.assigned_count ?? 0;
  const status = lot.status || 'active';

  if (status === 'inactive' || status === 'closed') return 'closed';
  if (opensAt != null && now < Number(opensAt)) return 'scheduled';
  if (closesAt != null && now > Number(closesAt)) return 'closed';
  if (maxReg != null && assigned >= Number(maxReg)) return 'full';
  return 'active';
}

async function fetchEventPriceLots(eventId) {
  const result = await fitflowPool.query(
    `SELECT pl.id, pl.event_id, pl.name, pl.price_cents, pl.sort_order, pl.max_registrations, pl.status,
            pl.opens_at, pl.closes_at,
            (SELECT COUNT(*)::int FROM fit_event_registrations r WHERE r.price_lot_id = pl.id) AS assigned_count
     FROM fit_event_price_lots pl
     WHERE pl.event_id = $1
     ORDER BY pl.sort_order ASC, pl.created_at ASC`,
    [eventId]
  ).catch(async () => {
    const fallback = await fitflowPool.query(
      `SELECT pl.id, pl.event_id, pl.name, pl.price_cents, pl.sort_order, pl.max_registrations, pl.status,
              (SELECT COUNT(*)::int FROM fit_event_registrations r WHERE r.price_lot_id = pl.id) AS assigned_count
       FROM fit_event_price_lots pl
       WHERE pl.event_id = $1
       ORDER BY pl.sort_order ASC, pl.created_at ASC`,
      [eventId]
    );
    return fallback;
  });
  return result.rows.map(mapPriceLotRow);
}

function pickCurrentLot(lots, now = Date.now()) {
  return lots.find((lot) => computeLotAvailability(lot, now) === 'active') || null;
}

'''

QUERY = r'''
  // events:getOpemPublicData — dados públicos do evento OPEM ITAPIPOCA (lotes, stats) para a landing page
  'events:getOpemPublicData': async () => {
    const event = await resolveOpemEvent();
    if (!event) {
      return { event: null, lots: [], currentLotId: null, stats: null, athletes: [] };
    }

    const lotsRaw = await fetchEventPriceLots(event.id);
    const now = Date.now();
    const lots = lotsRaw.map((lot) => ({
      ...lot,
      availability: computeLotAvailability(lot, now),
    }));
    const currentLot = pickCurrentLot(lots, now);

    const statsRes = await fitflowPool.query(
      `SELECT
         COUNT(*) FILTER (WHERE status NOT IN ('cancelled'))::int AS total,
         COUNT(*) FILTER (WHERE status IN ('confirmed', 'paid', 'checked_in'))::int AS confirmed,
         COUNT(*) FILTER (WHERE status = 'pending')::int AS pending
       FROM fit_event_registrations
       WHERE event_id = $1`,
      [event.id]
    );
    const statsRow = statsRes.rows[0] || {};

    const athletesRes = await fitflowPool.query(
      `SELECT m.name, m.photo_url, r.belt, r.academy
       FROM fit_event_registrations r
       JOIN members m ON r.student_id = m.id
       WHERE r.event_id = $1
         AND r.status NOT IN ('cancelled')
         AND m.photo_url IS NOT NULL AND m.photo_url <> ''
       ORDER BY r.created_at DESC
       LIMIT 12`,
      [event.id]
    );

    return {
      event: {
        id: event.id,
        title: event.title,
        startsAt: event.starts_at != null ? Number(event.starts_at) : null,
        priceCents: parseInt(event.price_cents || 0),
      },
      lots,
      currentLotId: currentLot?._id || null,
      stats: {
        totalRegistrations: statsRow.total || 0,
        confirmed: statsRow.confirmed || 0,
        pending: statsRow.pending || 0,
      },
      athletes: athletesRes.rows.map((r) => ({
        name: r.name,
        belt: r.belt || '',
        academy: r.academy || '',
        photoUrl: r.photo_url,
      })),
    };
  },

'''


def main() -> None:
    content = TARGET.read_text(encoding="utf-8")
    changed = False

    if "resolveOpemEvent" not in content:
        marker = "export const fitflowQueries = {"
        if marker not in content:
            raise SystemExit("marker for helpers not found")
        content = content.replace(marker, HELPERS + marker, 1)
        changed = True
        print("inserted helpers")

    if "getOpemPublicData" not in content:
        marker = "  // events:getMyRegistration — buscar a inscrição do próprio atleta logado no evento OPEM ITAPIPOCA"
        if marker not in content:
            raise SystemExit("marker for query not found")
        content = content.replace(marker, QUERY + marker, 1)
        changed = True
        print("inserted getOpemPublicData")

    if changed:
        backup = TARGET.with_suffix(".js.bak-opem")
        if not backup.exists():
            backup.write_text(TARGET.read_text(encoding="utf-8"), encoding="utf-8")
        TARGET.write_text(content, encoding="utf-8")
        print("patched", TARGET)
    else:
        print("already patched")


if __name__ == "__main__":
    main()
