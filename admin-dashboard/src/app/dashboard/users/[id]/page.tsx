import Link from "next/link";
import { notFound } from "next/navigation";

import { requireAdminSession } from "@/lib/dal";
import { adminBackendJson, BackendError } from "@/lib/backend";
import PageHeader from "@/components/PageHeader";
import StatusBadge from "@/components/StatusBadge";
import UserRowActions from "../UserRowActions";

interface AdminUserDetail {
  id: string;
  email: string;
  full_name: string | null;
  is_active: boolean;
  role: "user" | "admin";
  created_at: string;
  updated_at: string;
}

export default async function UserDetailPage(props: PageProps<"/dashboard/users/[id]">) {
  const { id } = await props.params;
  const { accessToken, user } = await requireAdminSession();

  let detail: AdminUserDetail;
  try {
    detail = await adminBackendJson<AdminUserDetail>(accessToken, `/admin/users/${id}`);
  } catch (e) {
    if (e instanceof BackendError && e.status === 404) notFound();
    throw e;
  }

  return (
    <div>
      <Link href="/dashboard/users" className="text-sm text-zinc-500 hover:underline dark:text-zinc-400">
        ← Back to users
      </Link>

      <div className="mt-3">
        <PageHeader
          title={detail.full_name || detail.email}
          description={detail.email}
          right={<UserRowActions userId={detail.id} isActive={detail.is_active} role={detail.role} isSelf={detail.id === user.id} />}
        />
      </div>

      <div className="flex flex-wrap gap-2">
        <StatusBadge status={detail.role === "admin" ? "ADMIN" : "USER"} />
        <StatusBadge status={detail.is_active ? "ACTIVE" : "DISABLED"} />
      </div>

      <dl className="mt-6 grid grid-cols-2 gap-4 rounded-lg border border-zinc-200 bg-white p-4 text-sm sm:grid-cols-3 dark:border-zinc-800 dark:bg-zinc-900">
        <div>
          <dt className="text-zinc-500 dark:text-zinc-400">User ID</dt>
          <dd className="mt-0.5 font-mono text-xs text-zinc-900 dark:text-zinc-100">{detail.id}</dd>
        </div>
        <div>
          <dt className="text-zinc-500 dark:text-zinc-400">Joined</dt>
          <dd className="mt-0.5 text-zinc-900 dark:text-zinc-100">{new Date(detail.created_at).toLocaleString()}</dd>
        </div>
        <div>
          <dt className="text-zinc-500 dark:text-zinc-400">Last updated</dt>
          <dd className="mt-0.5 text-zinc-900 dark:text-zinc-100">{new Date(detail.updated_at).toLocaleString()}</dd>
        </div>
      </dl>
    </div>
  );
}
