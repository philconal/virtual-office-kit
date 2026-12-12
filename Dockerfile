# artifact only, never run: virtual-office-backend copies /srv/kit into its image and serves it under /kit
FROM scratch
COPY out/kit /srv/kit
