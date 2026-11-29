/*
 * Linux D3XX FT_TRANSFER_CONF is 40 bytes (BOOL=bool), not 56 (BOOL=int).
 * Keep in sync with overlay protocol.c.
 */
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>

struct pvla_pipe_xfer_conf {
	uint8_t fPipeNotUsed;
	uint8_t fNonThreadSafeTransfer;
	uint8_t bURBCount;
	uint16_t wURBBufferCount;
	uint32_t dwURBBufferSize;
	uint32_t dwStreamingSize;
};

struct pvla_xfer_conf {
	uint16_t wStructSize;
	struct pvla_pipe_xfer_conf pipe[2];
	uint8_t fStopReadingOnURBUnderrun;
	uint8_t fBitBangMode;
	uint8_t fKeepDeviceSideBufferAfterReopen;
};

int main(void)
{
	if (sizeof(struct pvla_xfer_conf) != 40) {
		fprintf(stderr, "FAIL: FT_TRANSFER_CONF %zu, want 40\n",
			sizeof(struct pvla_xfer_conf));
		return 1;
	}
	if (offsetof(struct pvla_pipe_xfer_conf, dwURBBufferSize) != 8) {
		fprintf(stderr, "FAIL: dwURBBufferSize @%zu, want 8\n",
			offsetof(struct pvla_pipe_xfer_conf, dwURBBufferSize));
		return 1;
	}
	printf("PASS D3XX FT_TRANSFER_CONF 40 bytes (BOOL=bool)\n");
	return 0;
}
