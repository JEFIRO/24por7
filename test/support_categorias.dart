import 'package:app_24por7/src/model/categoria_produto.dart';

/// Categorias fixas para os testes de tela, sem chamar a API.
const categoriasDeTeste = CategoriasProduto(
  naoReduzirPreco: true,
  categorias: [
    CategoriaProduto(id: 'cat-bebidas', nome: 'Bebidas', margemPercentual: 30),
    CategoriaProduto(id: 'cat-doces', nome: 'Doces'),
    CategoriaProduto(id: 'cat-gelados', nome: 'Gelados'),
    CategoriaProduto(id: 'cat-mercearia', nome: 'Mercearia'),
    CategoriaProduto(
      id: 'cat-salgados',
      nome: 'Salgados',
      margemPercentual: 40,
    ),
  ],
);

void usarCategoriasDeTeste() =>
    CategoriaProdutoRepository.usarNosTestes(categoriasDeTeste);
