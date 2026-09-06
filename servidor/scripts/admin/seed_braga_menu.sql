-- Cardápio Espetinho dos Bragas (org slug: braga)
-- Fonte: cardápio impresso. Substitui os 8 itens demo.

BEGIN;

DELETE FROM grill_menu_items WHERE organization_slug = 'braga';
DELETE FROM grill_menu_categories WHERE organization_slug = 'braga';

INSERT INTO grill_menu_categories (organization_slug, nome) VALUES
  ('braga', 'Espetinhos'),
  ('braga', 'Espetinhos Especiais'),
  ('braga', 'Guarnições'),
  ('braga', 'Sucos'),
  ('braga', 'Refrigerantes'),
  ('braga', 'Bebidas'),
  ('braga', 'Cervejas'),
  ('braga', 'Sobremesas');

INSERT INTO grill_menu_items (
  id, organization_slug, nome, descricao, preco, categoria, image_url, ativo, created_at, updated_at
) VALUES

-- Espetinhos
(uuid_generate_v4(), 'braga', 'Gado', 'Espetinho de gado', 5.00, 'Espetinhos', 'https://api.fgaos.com.br/uploads/upload_1788540744918_d112ca1ff99bf61b90452e221430822f.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Porco', 'Espetinho de porco', 5.00, 'Espetinhos', 'https://api.fgaos.com.br/uploads/upload_1788540746746_8088cad247b961af9c46a5acdc2cbda7.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Frango', 'Espetinho de frango', 4.00, 'Espetinhos', 'https://api.fgaos.com.br/uploads/upload_1788540744326_528aa8f3d3ccb7fd7e1d5f8b7d7b9903.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Linguiça', 'Espetinho de linguiça', 4.00, 'Espetinhos', 'https://api.fgaos.com.br/uploads/upload_1788540745525_367dc16ce0fffe9098e987b5288af126.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Calabresa', 'Espetinho de calabresa', 4.00, 'Espetinhos', 'https://api.fgaos.com.br/uploads/upload_1788540743154_b08e9b084e73cdde87a189b66224d638.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Queijo', 'Espetinho de queijo coalho', 5.00, 'Espetinhos', 'https://api.fgaos.com.br/uploads/upload_1788540747199_74dfc92367cbef9ac7f05cb65ade1411.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Coração de Frango', 'Espetinho de coração de frango', 5.00, 'Espetinhos', 'https://api.fgaos.com.br/uploads/upload_1788540743740_c04f7b3e8256d0d056c6953b131863dd.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Coração Bovino', 'Espetinho de coração bovino', 4.00, 'Espetinhos', 'https://api.fgaos.com.br/uploads/upload_1788540743740_c04f7b3e8256d0d056c6953b131863dd.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Moela', 'Espetinho de moela', 4.00, 'Espetinhos', 'https://api.fgaos.com.br/uploads/upload_1788540746173_53289b8d298f8d61d2cf9c0cc74e6a6a.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Tripa', 'Espetinho de tripa', 5.00, 'Espetinhos', 'https://api.fgaos.com.br/uploads/upload_1788540748341_0e46f91af67554c74827132625fb5d43.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Toucinho', 'Espetinho de toucinho', 3.50, 'Espetinhos', 'https://api.fgaos.com.br/uploads/upload_1788540747802_5e95838f6a82064855ba187362e2092a.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Pão de Alho', 'Espetinho de pão de alho', 3.00, 'Espetinhos', 'https://api.fgaos.com.br/uploads/upload_1788540751161_88e90ea0b6cabc8357a3fb652b5c50b7.jpg', true, NOW(), NOW()),

-- Espetinhos Especiais
(uuid_generate_v4(), 'braga', 'Queijo com Orégano', 'Espetinho de queijo com orégano', 5.00, 'Espetinhos Especiais', 'https://api.fgaos.com.br/uploads/upload_1788540747199_74dfc92367cbef9ac7f05cb65ade1411.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Queijo com Melaço', 'Espetinho de queijo com melaço', 5.50, 'Espetinhos Especiais', 'https://api.fgaos.com.br/uploads/upload_1788540753347_fb5a1a1d904f0b31510a0221e8650343.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Calabresa c/ Queijo', 'Espetinho de calabresa com queijo', 5.00, 'Espetinhos Especiais', 'https://api.fgaos.com.br/uploads/upload_1788540739758_687c34d86fea2fac420f1a61287cef4c.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Gado c/ Bacon', 'Espetinho de gado com bacon', 5.50, 'Espetinhos Especiais', 'https://api.fgaos.com.br/uploads/upload_1788540749573_bd38cae796b491a5dbdc13a72963b3b6.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Porco c/ Bacon', 'Espetinho de porco com bacon', 5.50, 'Espetinhos Especiais', 'https://api.fgaos.com.br/uploads/upload_1788540751733_fd7249a57799893e40d9a0efacb076a9.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Frango c/ Bacon', 'Espetinho de frango com bacon', 5.50, 'Espetinhos Especiais', 'https://api.fgaos.com.br/uploads/upload_1788540748961_22adbb2dd6c623b7f041a811bdc9984d.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Queijo c/ Bacon', 'Espetinho de queijo com bacon', 5.50, 'Espetinhos Especiais', 'https://api.fgaos.com.br/uploads/upload_1788540752255_aefff0c1c6be56438e73f5e0b3eed8e1.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Queijo c/ Goiabada', 'Espetinho de queijo com goiabada', 5.50, 'Espetinhos Especiais', 'https://api.fgaos.com.br/uploads/upload_1788540752831_2cca4a52c312a5ed392c67a9aa303456.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Ovo de Codorna c/ Bacon', 'Espetinho de ovo de codorna com bacon', 6.00, 'Espetinhos Especiais', 'https://api.fgaos.com.br/uploads/upload_1788540750615_86181e7623bbd3cb4a68d8f43de9804c.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Asinha de Frango', 'Asinha de frango na brasa', 5.00, 'Espetinhos Especiais', 'https://api.fgaos.com.br/uploads/upload_1788540737219_b59c55996e3547ce8c279a58bec6fc24.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Coxinha da Asa', 'Coxinha da asa na brasa', 6.00, 'Espetinhos Especiais', 'https://api.fgaos.com.br/uploads/upload_1788540742543_dea7073cb44ff046c3c13b7254425244.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Camarão', 'Espetinho de camarão', 5.00, 'Espetinhos Especiais', 'https://api.fgaos.com.br/uploads/upload_1788540740935_7f5f548489fa6234a3ab57f74b01716c.jpg', true, NOW(), NOW()),

-- Guarnições
(uuid_generate_v4(), 'braga', 'Porção Baião', 'Porção de baião de dois', 8.00, 'Guarnições', 'https://api.fgaos.com.br/uploads/upload_1788540737795_5810acfda856e365906a00c8becb06d0.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Meia Porção Baião', 'Meia porção de baião de dois', 5.00, 'Guarnições', 'https://api.fgaos.com.br/uploads/upload_1788540737795_5810acfda856e365906a00c8becb06d0.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Porção Arroz Tropeiro', 'Porção de arroz tropeiro', 8.00, 'Guarnições', 'https://api.fgaos.com.br/uploads/upload_1788540736678_1c9e53e8360a7e12d743d77a5635e7d2.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Meia Porção Arroz Tropeiro', 'Meia porção de arroz tropeiro', 5.00, 'Guarnições', 'https://api.fgaos.com.br/uploads/upload_1788540736678_1c9e53e8360a7e12d743d77a5635e7d2.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Porção Arroz Branco', 'Porção de arroz branco', 5.00, 'Guarnições', 'https://api.fgaos.com.br/uploads/upload_1788540787517_6c21a616f3dc1d34946332a269c6eeef.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Meia Porção Arroz Branco', 'Meia porção de arroz branco', 3.00, 'Guarnições', 'https://api.fgaos.com.br/uploads/upload_1788540787517_6c21a616f3dc1d34946332a269c6eeef.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Porção Batata Frita', 'Porção de batata frita', 12.00, 'Guarnições', 'https://api.fgaos.com.br/uploads/upload_1788540784929_9ad681e18cf9672b639a6997ad07ddc9.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Meia Porção Batata Frita', 'Meia porção de batata frita', 7.00, 'Guarnições', 'https://api.fgaos.com.br/uploads/upload_1788540784929_9ad681e18cf9672b639a6997ad07ddc9.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Porção Macaxeira', 'Porção de macaxeira', 10.00, 'Guarnições', 'https://api.fgaos.com.br/uploads/upload_1788540750109_281a32cb990f2bacf3fad1c928fb7cb0.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Camarão Alho e Óleo', 'Porção de camarão alho e óleo', 25.00, 'Guarnições', 'https://api.fgaos.com.br/uploads/upload_1788540740339_9f33c01bc1e4c82e400278ce0c300f16.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Tapioca', 'Tapioca', 1.00, 'Guarnições', 'https://api.fgaos.com.br/uploads/upload_1788540754999_547c2ec15d5f20c2553dfa1dea60bd2e.jpg', true, NOW(), NOW()),

-- Sucos (copo / jarra)
(uuid_generate_v4(), 'braga', 'Suco de Abacaxi (Copo)', 'Copo de suco de abacaxi', 5.00, 'Sucos', 'https://api.fgaos.com.br/uploads/upload_1788541934381_52349af04f7a5aa9771d3f68adc72028.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Suco de Abacaxi (Jarra)', 'Jarra de suco de abacaxi', 10.00, 'Sucos', 'https://api.fgaos.com.br/uploads/upload_1788541934888_15b44e09e4ba1087d4cfeeb115afa49b.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Suco de Acerola (Copo)', 'Copo de suco de acerola', 5.00, 'Sucos', 'https://api.fgaos.com.br/uploads/upload_1788540754461_361988bd075b96abaed65d9df9879d9e.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Suco de Acerola (Jarra)', 'Jarra de suco de acerola', 10.00, 'Sucos', 'https://api.fgaos.com.br/uploads/upload_1788540754461_361988bd075b96abaed65d9df9879d9e.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Suco de Cajá (Copo)', 'Copo de suco de cajá', 5.00, 'Sucos', 'https://api.fgaos.com.br/uploads/upload_1788540754461_361988bd075b96abaed65d9df9879d9e.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Suco de Cajá (Jarra)', 'Jarra de suco de cajá', 10.00, 'Sucos', 'https://api.fgaos.com.br/uploads/upload_1788540754461_361988bd075b96abaed65d9df9879d9e.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Suco de Maracujá (Copo)', 'Copo de suco de maracujá', 5.00, 'Sucos', 'https://api.fgaos.com.br/uploads/upload_1788540754461_361988bd075b96abaed65d9df9879d9e.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Suco de Maracujá (Jarra)', 'Jarra de suco de maracujá', 10.00, 'Sucos', 'https://api.fgaos.com.br/uploads/upload_1788540754461_361988bd075b96abaed65d9df9879d9e.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Limonada (Copo)', 'Copo de limonada', 5.00, 'Sucos', 'https://api.fgaos.com.br/uploads/upload_1788541932887_bee72e80de4b90cd9f13a494436909a7.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Limonada (Jarra)', 'Jarra de limonada', 10.00, 'Sucos', 'https://api.fgaos.com.br/uploads/upload_1788541933339_c3e9f9169ebd63832eba4117e15ba15d.jpg', true, NOW(), NOW()),

-- Refrigerantes
(uuid_generate_v4(), 'braga', 'Coca-Cola 2L', 'Coca-Cola 2 litros', 13.00, 'Refrigerantes', 'https://api.fgaos.com.br/uploads/upload_1788540780922_a53eafbde5fa2990ce4c6d359bb374de.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Coca-Cola 1L', 'Coca-Cola 1 litro', 8.00, 'Refrigerantes', 'https://api.fgaos.com.br/uploads/upload_1788540780922_a53eafbde5fa2990ce4c6d359bb374de.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Coca-Cola 2L Zero', 'Coca-Cola Zero 2 litros', 13.00, 'Refrigerantes', 'https://api.fgaos.com.br/uploads/upload_1788540780922_a53eafbde5fa2990ce4c6d359bb374de.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Coca-Cola 1L Zero', 'Coca-Cola Zero 1 litro', 9.00, 'Refrigerantes', 'https://api.fgaos.com.br/uploads/upload_1788540780922_a53eafbde5fa2990ce4c6d359bb374de.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Coca-Cola 600ml', 'Coca-Cola 600ml', 7.00, 'Refrigerantes', 'https://api.fgaos.com.br/uploads/upload_1788540780922_a53eafbde5fa2990ce4c6d359bb374de.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Coca-Cola Zero 600ml', 'Coca-Cola Zero 600ml', 7.00, 'Refrigerantes', 'https://api.fgaos.com.br/uploads/upload_1788540780922_a53eafbde5fa2990ce4c6d359bb374de.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Coca-Cola Lata', 'Coca-Cola lata', 5.00, 'Refrigerantes', 'https://api.fgaos.com.br/uploads/upload_1788540780922_a53eafbde5fa2990ce4c6d359bb374de.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Coca-Cola Zero Lata', 'Coca-Cola Zero lata', 5.00, 'Refrigerantes', 'https://api.fgaos.com.br/uploads/upload_1788540780922_a53eafbde5fa2990ce4c6d359bb374de.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Coca-Cola KS', 'Coca-Cola KS', 4.00, 'Refrigerantes', 'https://api.fgaos.com.br/uploads/upload_1788540780922_a53eafbde5fa2990ce4c6d359bb374de.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Coca-Cola KS Zero', 'Coca-Cola KS Zero', 4.00, 'Refrigerantes', 'https://api.fgaos.com.br/uploads/upload_1788540780922_a53eafbde5fa2990ce4c6d359bb374de.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Coca-Cola 1L Pet', 'Coca-Cola 1L Pet', 9.00, 'Refrigerantes', 'https://api.fgaos.com.br/uploads/upload_1788540780922_a53eafbde5fa2990ce4c6d359bb374de.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Fanta 2L', 'Fanta 2 litros', 12.00, 'Refrigerantes', 'https://api.fgaos.com.br/uploads/upload_1788540753874_c148057bda979a274d1eacc45de181dd.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Fanta 1L', 'Fanta 1 litro', 8.00, 'Refrigerantes', 'https://api.fgaos.com.br/uploads/upload_1788540753874_c148057bda979a274d1eacc45de181dd.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Fanta Lata', 'Fanta lata', 5.00, 'Refrigerantes', 'https://api.fgaos.com.br/uploads/upload_1788540753874_c148057bda979a274d1eacc45de181dd.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Fanta KS', 'Fanta KS', 4.00, 'Refrigerantes', 'https://api.fgaos.com.br/uploads/upload_1788540753874_c148057bda979a274d1eacc45de181dd.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Sprite Lata', 'Sprite lata', 5.00, 'Refrigerantes', 'https://api.fgaos.com.br/uploads/upload_1788540753874_c148057bda979a274d1eacc45de181dd.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Kuat Lata', 'Kuat lata', 5.00, 'Refrigerantes', 'https://api.fgaos.com.br/uploads/upload_1788540753874_c148057bda979a274d1eacc45de181dd.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Schweppes Lata', 'Schweppes lata', 5.00, 'Refrigerantes', 'https://api.fgaos.com.br/uploads/upload_1788540753874_c148057bda979a274d1eacc45de181dd.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Kuat KS', 'Kuat KS', 4.00, 'Refrigerantes', 'https://api.fgaos.com.br/uploads/upload_1788540753874_c148057bda979a274d1eacc45de181dd.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'São Geraldo 600ml', 'São Geraldo 600ml', 8.00, 'Refrigerantes', 'https://api.fgaos.com.br/uploads/upload_1788540753874_c148057bda979a274d1eacc45de181dd.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'São Geraldo 1L', 'São Geraldo 1 litro', 9.00, 'Refrigerantes', 'https://api.fgaos.com.br/uploads/upload_1788540753874_c148057bda979a274d1eacc45de181dd.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Guaraná Antarctica 1L', 'Guaraná Antarctica 1 litro', 8.00, 'Refrigerantes', 'https://api.fgaos.com.br/uploads/upload_1788541932405_c4edffc564b5d70afaf3f45e457ca002.jpg', true, NOW(), NOW()),

-- Bebidas
(uuid_generate_v4(), 'braga', 'Black & White', 'Dose de Black & White', 10.00, 'Bebidas', 'https://api.fgaos.com.br/uploads/upload_1788540755521_3f0e8a63dbb264336173c962d8f8c8e4.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Red Label', 'Dose de Red Label', 12.00, 'Bebidas', 'https://api.fgaos.com.br/uploads/upload_1788540755521_3f0e8a63dbb264336173c962d8f8c8e4.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Campari', 'Dose de Campari', 10.00, 'Bebidas', 'https://api.fgaos.com.br/uploads/upload_1788540755521_3f0e8a63dbb264336173c962d8f8c8e4.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Vodka', 'Dose de vodka', 5.00, 'Bebidas', 'https://api.fgaos.com.br/uploads/upload_1788540755521_3f0e8a63dbb264336173c962d8f8c8e4.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Vinho', 'Taça de vinho', 7.00, 'Bebidas', 'https://api.fgaos.com.br/uploads/upload_1788540755521_3f0e8a63dbb264336173c962d8f8c8e4.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Dreher', 'Dose de Dreher', 4.00, 'Bebidas', 'https://api.fgaos.com.br/uploads/upload_1788540739237_d7a8766cf6d2ec6722b84d4f297f237c.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Rum Montilla', 'Dose de rum Montilla', 5.00, 'Bebidas', 'https://api.fgaos.com.br/uploads/upload_1788540739237_d7a8766cf6d2ec6722b84d4f297f237c.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Caipirinha', 'Caipirinha', 8.00, 'Bebidas', 'https://api.fgaos.com.br/uploads/upload_1788541622997_24d008950b6bee1ec8c48c4813b0a6bd.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Caipirosca', 'Caipirosca', 8.00, 'Bebidas', 'https://api.fgaos.com.br/uploads/upload_1788541623468_7a8038cfe9797d7fc7aad1dff3481711.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'White Horse', 'Dose de White Horse', 10.00, 'Bebidas', 'https://api.fgaos.com.br/uploads/upload_1788540755521_3f0e8a63dbb264336173c962d8f8c8e4.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Energético Monster', 'Energético Monster', 10.00, 'Bebidas', 'https://api.fgaos.com.br/uploads/upload_1788540753874_c148057bda979a274d1eacc45de181dd.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Energético Red Bull', 'Energético Red Bull', 12.00, 'Bebidas', 'https://api.fgaos.com.br/uploads/upload_1788540753874_c148057bda979a274d1eacc45de181dd.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Cachaça Dose', 'Dose de cachaça', 3.00, 'Bebidas', 'https://api.fgaos.com.br/uploads/upload_1788540739237_d7a8766cf6d2ec6722b84d4f297f237c.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Cachaça Copo', 'Copo de cachaça', 6.00, 'Bebidas', 'https://api.fgaos.com.br/uploads/upload_1788540739237_d7a8766cf6d2ec6722b84d4f297f237c.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Cachaça Empalhada Dose', 'Dose de cachaça empalhada', 5.00, 'Bebidas', 'https://api.fgaos.com.br/uploads/upload_1788540739237_d7a8766cf6d2ec6722b84d4f297f237c.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Cachaça Empalhada Copo', 'Copo de cachaça empalhada', 10.00, 'Bebidas', 'https://api.fgaos.com.br/uploads/upload_1788540739237_d7a8766cf6d2ec6722b84d4f297f237c.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Smirnoff Ice', 'Smirnoff Ice', 12.00, 'Bebidas', 'https://api.fgaos.com.br/uploads/upload_1788540753874_c148057bda979a274d1eacc45de181dd.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Cabaré Ice', 'Cabaré Ice', 10.00, 'Bebidas', 'https://api.fgaos.com.br/uploads/upload_1788540753874_c148057bda979a274d1eacc45de181dd.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Água Sem Gás', 'Água mineral sem gás', 3.00, 'Bebidas', 'https://api.fgaos.com.br/uploads/upload_1788540782827_7fb3f9a12b7557de4c0e5ee1cfd03da1.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Água Com Gás', 'Água mineral com gás', 3.50, 'Bebidas', 'https://api.fgaos.com.br/uploads/upload_1788540782827_7fb3f9a12b7557de4c0e5ee1cfd03da1.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Coco', 'Água de coco', 4.00, 'Bebidas', 'https://api.fgaos.com.br/uploads/upload_1788541623954_b2eb3d70c22d35c57fb45fd77a60f42d.jpg', true, NOW(), NOW()),

-- Cervejas 600ml
(uuid_generate_v4(), 'braga', 'Skol 600ml', 'Cerveja Skol 600ml', 11.00, 'Cervejas', 'https://api.fgaos.com.br/uploads/upload_1788540741962_1f411ed20d7be0a93ce969b16d870ca4.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Heineken 600ml', 'Cerveja Heineken 600ml', 15.00, 'Cervejas', 'https://api.fgaos.com.br/uploads/upload_1788541624420_dfdaf4d4a8c48fb4c9c68b76e16d45e5.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Budweiser 600ml', 'Cerveja Budweiser 600ml', 12.00, 'Cervejas', 'https://api.fgaos.com.br/uploads/upload_1788540741962_1f411ed20d7be0a93ce969b16d870ca4.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Spaten 600ml', 'Cerveja Spaten 600ml', 15.00, 'Cervejas', 'https://api.fgaos.com.br/uploads/upload_1788540741962_1f411ed20d7be0a93ce969b16d870ca4.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Eisenbahn 600ml', 'Cerveja Eisenbahn 600ml', 9.00, 'Cervejas', 'https://api.fgaos.com.br/uploads/upload_1788540741962_1f411ed20d7be0a93ce969b16d870ca4.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Amstel 600ml', 'Cerveja Amstel 600ml', 10.00, 'Cervejas', 'https://api.fgaos.com.br/uploads/upload_1788540741962_1f411ed20d7be0a93ce969b16d870ca4.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Petra 600ml', 'Cerveja Petra 600ml', 9.00, 'Cervejas', 'https://api.fgaos.com.br/uploads/upload_1788540741962_1f411ed20d7be0a93ce969b16d870ca4.jpg', true, NOW(), NOW()),

-- Cervejas Long Neck
(uuid_generate_v4(), 'braga', 'Heineken Long Neck', 'Heineken long neck', 10.00, 'Cervejas', 'https://api.fgaos.com.br/uploads/upload_1788541624889_dd9d6ad85e7412b1363a8acbed241731.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Corona Long Neck', 'Corona long neck', 10.00, 'Cervejas', 'https://api.fgaos.com.br/uploads/upload_1788540741962_1f411ed20d7be0a93ce969b16d870ca4.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Stella Artois Long Neck', 'Stella Artois long neck', 10.00, 'Cervejas', 'https://api.fgaos.com.br/uploads/upload_1788540741962_1f411ed20d7be0a93ce969b16d870ca4.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Budweiser Long Neck', 'Budweiser long neck', 8.00, 'Cervejas', 'https://api.fgaos.com.br/uploads/upload_1788540741962_1f411ed20d7be0a93ce969b16d870ca4.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Spaten Long Neck', 'Spaten long neck', 9.00, 'Cervejas', 'https://api.fgaos.com.br/uploads/upload_1788540741962_1f411ed20d7be0a93ce969b16d870ca4.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Skol Beats', 'Skol Beats', 10.00, 'Cervejas', 'https://api.fgaos.com.br/uploads/upload_1788540741962_1f411ed20d7be0a93ce969b16d870ca4.jpg', true, NOW(), NOW()),

-- Cervejas 300ml
(uuid_generate_v4(), 'braga', 'Skol 300ml', 'Cerveja Skol 300ml', 5.00, 'Cervejas', 'https://api.fgaos.com.br/uploads/upload_1788540741962_1f411ed20d7be0a93ce969b16d870ca4.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Bohemia 300ml', 'Cerveja Bohemia 300ml', 5.00, 'Cervejas', 'https://api.fgaos.com.br/uploads/upload_1788540741962_1f411ed20d7be0a93ce969b16d870ca4.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Devassa 300ml', 'Cerveja Devassa 300ml', 4.00, 'Cervejas', 'https://api.fgaos.com.br/uploads/upload_1788540741962_1f411ed20d7be0a93ce969b16d870ca4.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Brahma Duplo Malte 300ml', 'Brahma Duplo Malte 300ml', 5.00, 'Cervejas', 'https://api.fgaos.com.br/uploads/upload_1788540741962_1f411ed20d7be0a93ce969b16d870ca4.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Amstel 300ml', 'Cerveja Amstel 300ml', 4.50, 'Cervejas', 'https://api.fgaos.com.br/uploads/upload_1788540741962_1f411ed20d7be0a93ce969b16d870ca4.jpg', true, NOW(), NOW()),

-- Sobremesas
(uuid_generate_v4(), 'braga', 'Pudim', 'Pudim', 5.00, 'Sobremesas', 'https://api.fgaos.com.br/uploads/upload_1788541933839_ffce12dad60319b67d49ae3ab6cf0390.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Brigadeiro', 'Brigadeiro', 3.00, 'Sobremesas', 'https://api.fgaos.com.br/uploads/upload_1788540738775_67de989bc3bfab73d2918380222350d8.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Beijinho', 'Beijinho', 3.00, 'Sobremesas', 'https://api.fgaos.com.br/uploads/upload_1788540738289_296025872846501a4121fd04c97d6bd3.jpg', true, NOW(), NOW()),
(uuid_generate_v4(), 'braga', 'Casadinho', 'Casadinho', 3.00, 'Sobremesas', 'https://api.fgaos.com.br/uploads/upload_1788540741494_97264a47e7d1f760f9923e6b48d6881d.jpg', true, NOW(), NOW());

COMMIT;
