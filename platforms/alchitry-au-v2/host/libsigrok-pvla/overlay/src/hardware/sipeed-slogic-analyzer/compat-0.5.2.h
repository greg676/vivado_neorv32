/*
 * Helpers present in later libsigrok, not in the 0.5.2 tarball.
 * Used only when overlaying Sipeed's sipeed-slogic-analyzer onto 0.5.2.
 */
#ifndef PVLA_SIPEED_SLOGIC_COMPAT_052_H
#define PVLA_SIPEED_SLOGIC_COMPAT_052_H

#include <string.h>

static inline struct sr_dev_inst *sr_dev_inst_user_new(const char *vendor,
		const char *model, const char *version)
{
	struct sr_dev_inst *sdi = g_malloc0(sizeof(*sdi));

	sdi->vendor = g_strdup(vendor);
	sdi->model = g_strdup(model);
	sdi->version = g_strdup(version);
	sdi->inst_type = SR_INST_USER;
	sdi->status = SR_ST_INITIALIZING;
	return sdi;
}

static inline struct sr_channel_group *sr_channel_group_new(
		struct sr_dev_inst *sdi, const char *name, void *priv)
{
	struct sr_channel_group *cg = g_malloc0(sizeof(*cg));

	cg->name = g_strdup(name);
	cg->priv = priv;
	if (sdi)
		sdi->channel_groups = g_slist_append(sdi->channel_groups, cg);
	return cg;
}

static inline int std_i32_idx(GVariant *data, const int32_t a[], unsigned int n)
{
	int32_t v;
	unsigned int i;

	v = g_variant_get_int32(data);
	for (i = 0; i < n; i++) {
		if (a[i] == v)
			return (int)i;
	}
	return -1;
}

static inline int std_session_send_df_trigger(const struct sr_dev_inst *sdi)
{
	struct sr_datafeed_packet packet;

	memset(&packet, 0, sizeof(packet));
	packet.type = SR_DF_TRIGGER;
	return sr_session_send(sdi, &packet);
}

static inline struct sr_trigger *sr_session_trigger_get(struct sr_session *s)
{
	return s ? s->trigger : NULL;
}

#endif
