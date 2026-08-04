/* eslint-disable */
/**
 * Generated `api` utility.
 *
 * THIS CODE IS AUTOMATICALLY GENERATED.
 *
 * To regenerate, run `npx convex dev`.
 * @module
 */

import type * as adminAuth from "../adminAuth.js";
import type * as api_ from "../api.js";
import type * as cryptoUtils from "../cryptoUtils.js";
import type * as debug from "../debug.js";
import type * as debug_query from "../debug_query.js";
import type * as grill from "../grill.js";
import type * as gt_alerts from "../gt_alerts.js";
import type * as gt_clients from "../gt_clients.js";
import type * as gt_commands from "../gt_commands.js";
import type * as gt_expenses from "../gt_expenses.js";
import type * as gt_history from "../gt_history.js";
import type * as gt_plans from "../gt_plans.js";
import type * as gt_subscriptions from "../gt_subscriptions.js";
import type * as gt_system_setup from "../gt_system_setup.js";
import type * as gt_trackers from "../gt_trackers.js";
import type * as gt_trips from "../gt_trips.js";
import type * as gt_users from "../gt_users.js";
import type * as gt_vehicles from "../gt_vehicles.js";
import type * as system from "../system.js";
import type * as test_query from "../test_query.js";

import type {
  ApiFromModules,
  FilterApi,
  FunctionReference,
} from "convex/server";

declare const fullApi: ApiFromModules<{
  adminAuth: typeof adminAuth;
  api: typeof api_;
  cryptoUtils: typeof cryptoUtils;
  debug: typeof debug;
  debug_query: typeof debug_query;
  grill: typeof grill;
  gt_alerts: typeof gt_alerts;
  gt_clients: typeof gt_clients;
  gt_commands: typeof gt_commands;
  gt_expenses: typeof gt_expenses;
  gt_history: typeof gt_history;
  gt_plans: typeof gt_plans;
  gt_subscriptions: typeof gt_subscriptions;
  gt_system_setup: typeof gt_system_setup;
  gt_trackers: typeof gt_trackers;
  gt_trips: typeof gt_trips;
  gt_users: typeof gt_users;
  gt_vehicles: typeof gt_vehicles;
  system: typeof system;
  test_query: typeof test_query;
}>;

/**
 * A utility for referencing Convex functions in your app's public API.
 *
 * Usage:
 * ```js
 * const myFunctionReference = api.myModule.myFunction;
 * ```
 */
export declare const api: FilterApi<
  typeof fullApi,
  FunctionReference<any, "public">
>;

/**
 * A utility for referencing Convex functions in your app's internal API.
 *
 * Usage:
 * ```js
 * const myFunctionReference = internal.myModule.myFunction;
 * ```
 */
export declare const internal: FilterApi<
  typeof fullApi,
  FunctionReference<any, "internal">
>;

export declare const components: {};
