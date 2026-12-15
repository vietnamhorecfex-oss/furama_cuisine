import { getPool } from '@/db/client';
import { reply, signedIn } from '@/lib/server/member/http';
import { ProfileBody, refusedField } from '@/lib/server/member/input';
import { deleteMember, loadCard, updateProfile } from '@/lib/server/member/members';

/* The signed-in member's own card: read it, change the name or phone, erase everything. */

const card = async (id: string) => {
  const found = await loadCard(getPool(), { id });
  return found ? reply(200, found) : reply(401, { error: 'signed_out' });
};

export async function GET(request: Request) {
  return signedIn(request, 'card', card);
}

export async function PATCH(request: Request) {
  const body = ProfileBody.safeParse(await request.json().catch(() => null));
  if (!body.success) return reply(400, { error: 'invalid', field: refusedField(body.error) });
  return signedIn(request, 'card', async (id) => {
    await updateProfile(getPool(), id, body.data);
    return card(id);
  });
}

export async function DELETE(request: Request) {
  return signedIn(request, 'card', async (id) => {
    await deleteMember(getPool(), null, id);
    return reply(200, { ok: true });
  });
}
