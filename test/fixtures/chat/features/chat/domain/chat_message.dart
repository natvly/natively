enum Delivery { sent, delivered, read }

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.text,
    required this.outgoing,
    required this.day,
    required this.time,
    this.delivery = Delivery.sent,
    this.quote,
  });

  final String id;
  final String text;
  final bool outgoing;
  final String day;
  final String time;
  final Delivery delivery;
  final ChatMessage? quote;

  ChatMessage withDelivery(Delivery value) => ChatMessage(
    id: id,
    text: text,
    outgoing: outgoing,
    day: day,
    time: time,
    delivery: value,
    quote: quote,
  );
}
