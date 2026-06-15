class MockData {
  static String userName = "Ibu Siti"; // Nanti ganti ambil dari user login

  static List<Map<String, dynamic>> stats = [
    {'title': 'SEKOLAH TERDEKAT', 'value': '12', 'color': 0xFF22c55e}, // Hijau
    {
      'title': 'TOTAL FAVORIT MITRA',
      'value': '45',
      'color': 0xFF38bdf8,
    }, // Biru
    {'title': 'ULASAN ANDA', 'value': '8', 'color': 0xFFf59e0b}, // Kuning
  ];

  static List<Map<String, dynamic>> schools = [
    {
      'name': 'SDN 02 Jakarta Selatan',
      'address': 'Jl. Melati No. 45, Kebayoran Baru',
      'image':
          'https://images.unsplash.com/photo-1580582932707-520aed937b7b?auto=format&fit=crop&w=500',
      'badge': 'Menu Terbit',
      'menu_items': ['🍚', '🍗'], // Emoji representasi menu
      'menu_count': 3,
    },
  ];

  static List<Map<String, dynamic>> mitras = [
    {
      'name': 'Catering Berkah Mandiri',
      'address': 'Jl. Kebon Sirih No. 45, Jakarta Pusat',
      'image':
          'https://images.unsplash.com/photo-1521587760476-6c12a4b040da?auto=format&fit=crop&w=500',
      'rating': 4.9,
      'badge': 'FAVORIT',
    },
    {
      'name': 'Dapur Sehat Nusantara',
      'address': 'Jl. Melati No. 12, Kebayoran Baru',
      'image':
          'https://images.unsplash.com/photo-1577896851231-70ef18881754?auto=format&fit=crop&w=500',
      'rating': 4.8,
      'badge': 'SANGAT BERSIH',
    },
  ];
}
