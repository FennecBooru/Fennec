# frozen_string_literal: true

# libvips uses a thread per cpu for each operation, in every web and job thread. VIPS_CONCURRENCY overrides this
Vips.concurrency_set(1) if ENV["VIPS_CONCURRENCY"].blank?

# each image is only processed once, so the operation cache only holds on to memory
Vips.cache_set_max(0)

# only the formats we accept, unblocking a loader also unblocks its file/buffer/source versions
Vips.block("VipsForeignLoad", true)
%w[VipsForeignLoadJpeg VipsForeignLoadPng VipsForeignLoadNsgif VipsForeignLoadWebp].each do |loader|
  Vips.block(loader, false)
end
