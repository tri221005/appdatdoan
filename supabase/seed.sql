-- =============================================================================
-- BếpNhanh — Public Catalog Seed Data (8 Saigon Restaurants + Menu Items)
-- Run this file AFTER supabase/schema.sql in Supabase Dashboard -> SQL Editor.
-- =============================================================================

insert into public.restaurants (
  id, name, category, district, emoji, rating, distance_km,
  review_count, base_eta_minutes, tags, supports_pickup, accent_color_value
) values
  ('res_pho_thin', 'Phở Thìn Bờ Hồ 1955', 'Phở & Bún', 'Quận 1 · 1.2 km', '🍜', 4.9, 1.2, 2480, 18, '["lowOil","fastUnder20m","selfPickup"]'::jsonb, true, 4279203438),
  ('res_bep_xanh', 'Bếp Xanh Eat Clean & Bowl', 'Healthy & Salad', 'Quận 3 · 1.8 km', '🥗', 4.8, 1.8, 1620, 19, '["eatClean","lowOil","fastUnder20m","selfPickup"]'::jsonb, true, 4279599165),
  ('res_com_tam', 'Cơm Tấm Sườn Nướng Sài Gòn', 'Cơm Việt', 'Phú Nhuận · 2.4 km', '🍛', 4.8, 2.4, 3150, 24, '["under50k","selfPickup"]'::jsonb, true, 4290920716),
  ('res_chay_an_lac', 'Chay An Lạc · Bếp Thuần Thực Vật', 'Đồ Chay', 'Quận 3 · 1.5 km', '🥬', 4.9, 1.5, 980, 17, '["vegetarian","lowOil","eatClean","fastUnder20m","selfPickup"]'::jsonb, true, 4278483031),
  ('res_banh_mi_express', 'Bánh Mì Sài Gòn Nóng Giòn', 'Ăn Nhanh', 'Quận 1 · 0.8 km', '🥖', 4.7, 0.8, 4120, 14, '["under50k","fastUnder20m","selfPickup"]'::jsonb, true, 4290007817),
  ('res_bun_bo_hue', 'Bún Bò Huế O Xuân', 'Phở & Bún', 'Bình Thạnh · 3.3 km', '🍲', 4.8, 3.3, 1870, 28, '["selfPickup"]'::jsonb, true, 4290646588),
  ('res_tra_moc', 'Mộc Tea & Gà Rán Giòn', 'Trà Sữa & Ăn Vặt', 'Quận 10 · 2.8 km', '🧋', 4.7, 2.8, 2290, 22, '["under50k","selfPickup"]'::jsonb, true, 4286331885),
  ('res_sushi_zen', 'Zen Kitchen · Cơm Nhật Nóng', 'Món Nhật', 'Quận 2 · 4.2 km', '🍱', 4.9, 4.2, 1340, 30, '["eatClean","lowOil"]'::jsonb, false, 4280110808)
on conflict (id) do update set
  name = excluded.name,
  category = excluded.category,
  district = excluded.district,
  emoji = excluded.emoji,
  rating = excluded.rating,
  distance_km = excluded.distance_km,
  review_count = excluded.review_count,
  base_eta_minutes = excluded.base_eta_minutes,
  tags = excluded.tags,
  supports_pickup = excluded.supports_pickup,
  accent_color_value = excluded.accent_color_value;

insert into public.menu_items (
  id, restaurant_id, name, description, emoji, price_vnd,
  prep_minutes, dietary_tags, calories, is_signature
) values
  -- Phở Thìn Bờ Hồ 1955
  ('pho_tai_lan', 'res_pho_thin', 'Phở Tái Lăn Truyền Thống', 'Thịt bò xào gừng tỏi thơm lừng, nước dùng ninh xương 12 giờ.', '🍜', 58000, 8, '["fastUnder20m"]'::jsonb, 490, true),
  ('pho_ga_ta', 'res_pho_thin', 'Phở Gà Ta Xé Phay Ít Béo', 'Ức gà ta thả vườn, nước dùng trong thanh, không dầu mỡ.', '🍲', 48000, 7, '["lowOil","under50k"]'::jsonb, 380, false),
  ('quay_gion', 'res_pho_thin', 'Quẩy Nóng Giòn (Đĩa 4 Chiếc)', 'Chiên mới mỗi lượt, ít ngấm dầu, ăn kèm phở nóng.', '🥖', 15000, 3, '["under50k"]'::jsonb, 190, false),
  ('tra_da_chanh', 'res_pho_thin', 'Trà Chanh Mật Ong Nhà Nấu', 'Trà nhài ủ lạnh cùng mật ong rừng và chanh tươi.', '🍋', 22000, 2, '["lowOil","under50k"]'::jsonb, 85, false),

  -- Bếp Xanh Eat Clean & Bowl
  ('bowl_uc_ga', 'res_bep_xanh', 'Cơm Gạo Lứt Ức Gà Áp Chảo', 'Ức gà thảo mộc sous-vide, bông cải hấp, sốt mè rang ít béo.', '🥗', 65000, 10, '["eatClean","lowOil"]'::jsonb, 420, true),
  ('salad_ca_hoi', 'res_bep_xanh', 'Poke Cá Hồi Na Uy & Bơ Sáp', 'Cá hồi tươi cắt hạt lựu, đậu nành Nhật, rong biển, sốt ponzu.', '🍣', 89000, 10, '["eatClean","lowOil"]'::jsonb, 460, false),
  ('banh_mi_den', 'res_bep_xanh', 'Bánh Mì Nguyên Cám Trứng Bơ', 'Bánh mì sourdough nướng giòn, trứng chần và bơ nghiền.', '🥑', 45000, 6, '["eatClean","lowOil","under50k"]'::jsonb, 340, false),
  ('sua_hat_hanh_nhan', 'res_bep_xanh', 'Sữa Hạt Hạnh Nhân Không Đường', 'Xay tươi trong ngày, giàu đạm thực vật.', '🥛', 29000, 2, '["eatClean","vegetarian","under50k"]'::jsonb, 110, false),

  -- Cơm Tấm Sườn Nướng Sài Gòn
  ('com_suon_bi_cha', 'res_com_tam', 'Cơm Tấm Sườn Bì Chả Trứng', 'Sườn cốt lết nướng than hoa, chả trứng hấp, đồ chua giòn.', '🍛', 59000, 10, '[]'::jsonb, 640, true),
  ('com_suon_nuong', 'res_com_tam', 'Cơm Tấm Sườn Nướng Mật Ong', 'Phần tiêu chuẩn no bụng, tặng kèm canh rong biển nóng.', '🍖', 45000, 8, '["under50k"]'::jsonb, 560, false),
  ('canh_kho_qua', 'res_com_tam', 'Canh Khổ Qua Dồn Thịt Nóng', 'Hầm mềm thanh mát, ít dầu mỡ, đóng hộp giữ nhiệt.', '🥣', 25000, 5, '["lowOil","under50k"]'::jsonb, 160, false),

  -- Chay An Lạc · Bếp Thuần Thực Vật
  ('bun_hue_chay', 'res_chay_an_lac', 'Bún Bò Huế Chay Nấm Đùi Gà', 'Nước dùng rau củ ninh sả thơm nồng, chả lụa chay & nấm tươi.', '🍜', 46000, 7, '["vegetarian","lowOil","under50k"]'::jsonb, 360, true),
  ('com_chay_thap_cam', 'res_chay_an_lac', 'Cơm Gạo Lứt Chay Ngũ Sắc', 'Đậu hũ sốt nấm đông cô, rau củ luộc chấm kho quẹt chay.', '🍱', 52000, 8, '["vegetarian","eatClean","lowOil"]'::jsonb, 410, false),
  ('goi_cuon_chay', 'res_chay_an_lac', 'Gỏi Cuốn Bơ Đậu Hũ (4 Cuốn)', 'Cuốn tươi rau thơm & bơ sáp, chấm tương đậu phộng nhà làm.', '🌯', 35000, 5, '["vegetarian","eatClean","under50k"]'::jsonb, 260, false),

  -- Bánh Mì Sài Gòn Nóng Giòn
  ('bm_dac_biet', 'res_banh_mi_express', 'Bánh Mì Pate Thịt Nguội Đặc Biệt', 'Ổ bánh mì nướng nóng giòn, pate gan béo ngậy, chả lụa & dưa leo.', '🥖', 38000, 4, '["under50k","fastUnder20m"]'::jsonb, 440, true),
  ('bm_ga_xe', 'res_banh_mi_express', 'Bánh Mì Gà Xé Sốt Chanh Dây Ít Béo', 'Ức gà xé mềm, sốt chanh dây thanh nhẹ, nhiều rau mùi.', '🥪', 35000, 4, '["lowOil","under50k","fastUnder20m"]'::jsonb, 360, false),
  ('ca_phe_sua', 'res_banh_mi_express', 'Cà Phê Sữa Đá Phin Truyền Thống', 'Robusta rang mộc đậm đà, đóng chai kín chống đổ.', '🧋', 28000, 3, '["under50k"]'::jsonb, 140, false),

  -- Bún Bò Huế O Xuân
  ('bbh_dac_biet', 'res_bun_bo_hue', 'Bún Bò Huế Đặc Biệt Gân Nạm Chả Cua', 'Nước dùng mắm ruốc Huế chuẩn vị, đóng riêng bún và nước nóng.', '🍲', 68000, 10, '[]'::jsonb, 590, true),
  ('bbh_tai_nam', 'res_bun_bo_hue', 'Bún Bò Tái Nạm Ít Mỡ', 'Thịt bò bắp thái mỏng, vớt sạch váng dầu, ăn kèm rau sống.', '🍜', 54000, 8, '["lowOil"]'::jsonb, 470, false),
  ('banh_bot_loc', 'res_bun_bo_hue', 'Bánh Bột Lọc Tôm Thịt (8 Cái)', 'Gói lá chuối hấp nóng, chấm nước mắm ớt Huế.', '🥟', 32000, 5, '["under50k"]'::jsonb, 290, false),

  -- Mộc Tea & Gà Rán Giòn
  ('tra_oolong_vai', 'res_tra_moc', 'Trà Ô Long Vải Tươi Ít Đường', 'Trà ô long Bảo Lộc pha mới, 3 quả vải mọng nước.', '🧋', 39000, 4, '["lowOil","under50k"]'::jsonb, 170, true),
  ('ga_sot_mat_ong', 'res_tra_moc', 'Gà Không Xương Sốt Mật Ong Tỏi', 'Hộp 6 miếng gà giòn rụm, đóng hộp giấy thoát hơi chống ỉu.', '🍗', 55000, 10, '[]'::jsonb, 510, false),
  ('khoai_lang_lac', 'res_tra_moc', 'Khoai Lang Kén Lắc Phô Mai', 'Giòn ngoài dẻo trong, hộp riêng giữ độ giòn.', '🍟', 29000, 6, '["vegetarian","under50k"]'::jsonb, 310, false),

  -- Zen Kitchen · Cơm Nhật Nóng
  ('com_ca_hoi_teri', 'res_sushi_zen', 'Cơm Cá Hồi Nướng Teriyaki', 'Cá hồi phi lê nướng sốt teriyaki ít ngọt, súp miso nóng.', '🍱', 85000, 12, '["eatClean","lowOil"]'::jsonb, 520, true),
  ('udon_bo_nhat', 'res_sushi_zen', 'Mì Udon Bò Mỹ Nước Dùng Dashi', 'Sợi udon tươi dai mềm, nước dùng tảo bẹ thanh ngọt.', '🍜', 74000, 10, '["lowOil"]'::jsonb, 480, false),
  ('edamame_muoi_bien', 'res_sushi_zen', 'Đậu Nành Nhật Hấp Muối Biển', 'Món khai vị giàu chất xơ, không dầu mỡ.', '🫛', 28000, 4, '["eatClean","vegetarian","lowOil","under50k"]'::jsonb, 140, false)
on conflict (id) do update set
  restaurant_id = excluded.restaurant_id,
  name = excluded.name,
  description = excluded.description,
  emoji = excluded.emoji,
  price_vnd = excluded.price_vnd,
  prep_minutes = excluded.prep_minutes,
  dietary_tags = excluded.dietary_tags,
  calories = excluded.calories,
  is_signature = excluded.is_signature;
