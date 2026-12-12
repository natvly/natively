import '../domain/chat_message.dart';

const initialMessages = [
  ChatMessage(
    id: 'seed-1',
    text: 'Have you seen the new garden beds? 🌱',
    outgoing: false,
    day: 'Yesterday',
    time: '10:04',
  ),
  ChatMessage(
    id: 'seed-2',
    text:
        'Yes! Let’s make a planting plan.\nHerbs on one side, flowers on the other.',
    outgoing: true,
    day: 'Yesterday',
    time: '10:06',
    delivery: Delivery.read,
  ),
  ChatMessage(
    id: 'seed-3',
    text:
        'I can bring basil and mint. The mint needs its own pot because it spreads quickly.',
    outgoing: false,
    day: 'Yesterday',
    time: '10:08',
  ),
  ChatMessage(
    id: 'seed-4',
    text: 'Good idea. I’ll bring a notebook 📒',
    outgoing: true,
    day: 'Yesterday',
    time: '10:10',
    delivery: Delivery.read,
  ),
  ChatMessage(
    id: 'seed-5',
    text: 'Saturday works for me.\nShall we meet by the gate?',
    outgoing: false,
    day: 'Today',
    time: '11:40',
  ),
  ChatMessage(
    id: 'seed-6',
    text: 'See you at ten!',
    outgoing: true,
    day: 'Today',
    time: '11:42',
    delivery: Delivery.delivered,
    quote: ChatMessage(
      id: 'seed-5',
      text: 'Saturday works for me.\nShall we meet by the gate?',
      outgoing: false,
      day: 'Today',
      time: '11:40',
    ),
  ),
  ChatMessage(
    id: 'seed-7',
    text: 'Perfect 😊\nمرحبا بالحديقة — welcome to the garden!',
    outgoing: false,
    day: 'Today',
    time: '11:43',
  ),
];
