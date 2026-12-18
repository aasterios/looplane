import 'package:flutter_test/flutter_test.dart';
import 'package:looplane/logic/wiki_links.dart';

void main() {
  test('a page of each game\'s wiki, spaces as underscores', () {
    expect(wikiPage('etoh', 'Tower of Hecc').toString(), 'https://jtoh.fandom.com/wiki/Tower_of_Hecc');
    expect(wikiPage('tea', 'Some Tower').toString(), 'https://pom2.fandom.com/wiki/Some_Tower');
  });

  test('realm pages and odd characters', () {
    expect(wikiPage('etoh', 'Ring 1').toString(), 'https://jtoh.fandom.com/wiki/Ring_1');
    expect(wikiPage('etoh', 'Garden of Eeshöl').toString(), 'https://jtoh.fandom.com/wiki/Garden_of_Eesh%C3%B6l');
    expect(wikiPage('etoh', "Citadel of Laptops & Snacks?").toString(),
        'https://jtoh.fandom.com/wiki/Citadel_of_Laptops_%26_Snacks%3F');
  });

  test('an unknown game has no wiki', () => expect(wikiPageOrNull('nope', 'X'), isNull));
}
