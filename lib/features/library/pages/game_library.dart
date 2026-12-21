import 'package:material_ui/material_ui.dart';

class GameLibrary extends StatefulWidget {
  const new({super.key});

  @override
  State<GameLibrary> createState() => _GameLibraryState();
}

class _GameLibraryState extends State<GameLibrary> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: SafeArea(
          child: Row(
            mainAxisAlignment: .spaceBetween,
            children: [
              Column(
                crossAxisAlignment: .start,
                children: [
                  Text(
                    "Biblioteca",
                    style: TextStyle(fontSize: 35, fontWeight: .w600),
                  ),
                  Text(
                    "X jogos na sua coleção", // X placeholder pro número de jogos atuais
                    style: TextStyle(),
                  ),
                ],
              ),
              SizedBox(
                width: 50,
                height: 50,
                child: ElevatedButton(
                  onPressed: null, // Adicionar lógica para filtro de jogos
                  style: ElevatedButton.styleFrom(
                    padding: EdgeInsets.zero,
                    shape: const RoundedRectangleBorder(
                      borderRadius: .all(.circular(20)),
                    ),
                  ),
                  child: Icon(Icons.filter_list),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
