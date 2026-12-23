import 'package:flutter/widgets.dart';

import '../theme/tokens.dart';
import 'drawing.dart';
import 'marks.dart';

/// What lies behind a picture.
enum Tint { coral, yellow, sky, leaf }

/// The pictures of categories, wallets and other things. The keys of
/// categories are stored in the data: never rename or remove one.
const _pictures = <String, (Tint, String)>{
  'food': (
    Tint.coral,
    '''
s T 2.6 M31 5L22 22
s T 2.6 M38 8L26 22
e 24 23 14 6.5 W
p R M7 23H41C41 34 34 40 24 40C14 40 7 34 7 23Z
r 17 38 14 4 2 D
s Y 2.6 M12.5 29.5C19 32.5 29 32.5 35.5 29.5''',
  ),
  'cafe': (
    Tint.yellow,
    '''
s R 3 M26 14L31 4
p W M13 15H35L32 42H16Z
p O M13.8 22H34.2L32 42H16Z
r 18 25 6 6 1.5 Y 12
r 25 30 6 6 1.5 Y -15
r 11 11 26 5.5 2.7 B''',
  ),
  'basket': (
    Tint.leaf,
    '''
r 28 6 5 18 2.5 O 18
c 17 17 7 R
s H 2 M17 10V7
c 26 19 6 G
p T M8 23H40L36 41H12Z
s U 2.4 M17 28L18 36M24 28V36M31 28L30 36
r 5 20 38 5.5 2.7 U''',
  ),
  'train': (
    Tint.sky,
    '''
s L 3 M16 37L12 43M32 37L36 43M14 41H34
r 10 5 28 33 8 W
r 10 25 28 5 0 B
r 14 11 20 12 3 N
c 16.5 33.5 2 Y
c 31.5 33.5 2 Y
r 19 7 10 2 1 R''',
  ),
  'fuel': (
    Tint.coral,
    '''
s L 3 M30 22H32C34 22 35 23 35 25V31C35 36 41 36 41 31V18L36 12
r 9 7 21 33 4 R
r 13 11 13 9 2 W
p Y M19.5 23C22.5 27 24 29 24 31.2C24 33.6 22 35.5 19.5 35.5C17 35.5 15 33.6 15 31.2C15 29 16.5 27 19.5 23Z
r 6 38 27 4 2 L''',
  ),
  'bag': (
    Tint.yellow,
    '''
s U 3 M17 20V14C17 5 31 5 31 14V20
p R M11 16H37L39.500 41H8.500Z
p D M9.3 33H38.7L39.500 41H8.500Z
c 17 21 2 C
c 31 21 2 C''',
  ),
  'bolt': (
    Tint.sky,
    '''
p Y M24 5C33 5 38 11.500 38 19C38 25 34 28 31.500 33H16.500C14 28 10 25 10 19C10 11.500 15 5 24 5Z
s O 2.6 M18.500 20L22 24L26 17.500L29.500 22
r 16.500 33 15 4.500 2 S
r 18.500 38.500 11 4 2 L''',
  ),
  'home': (
    Tint.sky,
    '''
r 32 9 5 12 1 D
p C M11 21H37V41H11Z
p R M24 6L43 23.500H5Z
r 20 28 8.500 13 1.500 B
c 26 35 1 Y
s D 2.6 M24 6L43 23.500H5Z''',
  ),
  'phone': (
    Tint.sky,
    '''
r 13 4 22 40 5 N
r 15.500 8 17 29 2 S
r 21.500 39 5 2 1 C
s W 2.6 M18.500 21C21.500 17.500 26.500 17.500 29.500 21
s W 2.6 M21 25C22.700 23 25.300 23 27 25
c 24 29 1.8 W''',
  ),
  'health': (
    Tint.coral,
    '''
p R M24 42C10 33 5 26 5 18.500C5 11.500 10 7.500 15 7.500C19 7.500 22 9.500 24 13C26 9.500 29 7.500 33 7.500C38 7.500 43 11.500 43 18.500C43 26 38 33 24 42Z
r 21.500 16 5 16 1.500 W
r 16 21.500 16 5 1.500 W''',
  ),
  'game': (
    Tint.sky,
    '''
p B M14 13H34C42 13 46 37 38.500 37C34 37 32.500 30 29 30H19C15.500 30 14 37 9.500 37C2 37 6 13 14 13Z
r 11 20 10 3.400 1.700 W
r 14.300 16.700 3.400 10 1.700 W
c 31 19 2.400 Y
c 35.500 23.500 2.400 R''',
  ),
  'repeat': (
    Tint.coral,
    '''
r 7 9 34 33 5 W
p R M12 9H36C39 9 41 11 41 14V18H7V14C7 11 9 9 12 9Z
r 14 5 4 9 2 L
r 30 5 4 9 2 L
s B 3 M31 30C31 34 28 36.500 24 36.500C20 36.500 17 34 17 30.500C17 27 20 24.500 24 24.500H29
s B 3 M26 21L29.800 24.500L26 28''',
  ),
  'spa': (
    Tint.coral,
    '''
p R M20 20V12L28 6V20Z
r 18.500 19 11 9 0 Y
r 16.500 27 15 16 2.500 L
s O 2.6 M38 8V15M34.500 11.500H41.500
s O 2.4 M10 15V20M7.500 17.500H12.500''',
  ),
  'school': (
    Tint.sky,
    '''
p B M13 20V33C17 38 31 38 35 33V20Z
p N M24 8L45 18.500L24 29L3 18.500Z
s Y 2.6 M24 18.500L40 22V31
c 40 33 2.800 Y''',
  ),
  'family': (
    Tint.yellow,
    '''
c 16 14 6.500 T
p B M5 41C5 28 10 23 16 23C22 23 27 28 27 41Z
c 33 21 5.500 T
p R M23.500 41C23.500 32 28 28.500 33 28.500C38 28.500 43 32 43 41Z
p U M9.500 14C9.500 5 22.500 5 22.500 14C19 13 17 11.500 16 10C15 12 12.500 13.500 9.500 14Z
p U M27.500 21C27.500 13.500 38.500 13.500 38.500 21C35 20.500 33 19.500 32 18C31 19.500 29.500 20.500 27.500 21Z''',
  ),
  'pet': (
    Tint.leaf,
    '''
p O M9 8L19 14H29L39 8V27C39 36 33 42 24 42C15 42 9 36 9 27Z
p D M12 13.500L17.500 16.500L12 20Z
p D M36 13.500L30.500 16.500L36 20Z
e 24 33 8 6 C
c 17.500 25.500 2.200 N
c 30.500 25.500 2.200 N
e 24 30 2.200 1.600 N
s N 1.800 M24 31.500V33.500C23 35.500 20.500 35.500 20 34M24 33.500C25 35.500 27.500 35.500 28 34''',
  ),
  'flight': (
    Tint.sky,
    '''
p B M22 28L44 6L31 42Z
p S M4 22L44 6L22 28Z
p N M16 25L22 28L20.500 39Z
s W 2.4 M5 34L10 31M9 41L14 37''',
  ),
  'gift': (
    Tint.yellow,
    '''
s D 3 M24 14C17 14 12 11 14.500 7.500C17 4 23 8.500 24 14C25 8.500 31 4 33.500 7.500C36 11 31 14 24 14
r 9 20 30 22 3 B
r 6 13.500 36 8.500 2.500 S
r 20.500 13.500 7 28.500 0 R''',
  ),
  'receipt': (
    Tint.coral,
    '''
p W M11 5H37V43L32.700 39.500L28.300 43L24 39.500L19.700 43L15.300 39.500L11 43Z
s R 3 M17 13H31
s L 2.4 M17 20H31M17 26H26
s Y 3 M17 32.500H31''',
  ),
  'payments': (
    Tint.leaf,
    '''
r 11 8 34 20 3 H
r 3 16 36 22 3 G
c 21 27 7 C
s H 2.6 M21 23.500V30.500
c 8 21 1.800 C
c 34 33 1.800 C''',
  ),
  'work': (
    Tint.yellow,
    '''
s L 3 M17 14V10.500C17 8.500 18 7.500 20 7.500H28C30 7.500 31 8.500 31 10.500V14
r 5 13 38 28 4 T
p U M9 13H39C41.500 13 43 14.500 43 17V23C36 28 12 28 5 23V17C5 14.500 6.500 13 9 13Z
r 21 22.500 6 8 2 Y''',
  ),
  'store': (
    Tint.coral,
    '''
p C M9 19H39V42H9Z
r 13 27 10 15 1.500 B
r 27 27 8.500 8.500 1.500 S
p W M9 6H39L44 18C44 23 37 23 37 18.500C37 23 30.500 23 30.500 18.500C30.500 23 24 23 24 18.500C24 23 17.500 23 17.500 18.500C17.500 23 11 23 11 18.500C11 23 4 23 4 18Z
p R M9 6H15L11 18.500C11 23 4 23 4 18ZM20.500 6H24V18.500C24 23 17.500 23 17.500 18.500ZM29 6H33.500L37 18.500C37 23 30.500 23 30.500 18.500Z''',
  ),
  'sell': (
    Tint.leaf,
    '''
p R M23 7H38C40 7 41 8 41 10V25L24 42C22.600 43.400 21 43.400 19.600 42L6 28.400C4.600 27 4.600 25.400 6 24Z
c 34 14 3 C
s C 3 M15.500 26.500L22.500 33.500M21 21L28 28''',
  ),
  'star': (
    Tint.sky,
    '''
p Y M24 5L29.800 17.200L43 19L33.300 28.200L35.700 41.500L24 35L12.300 41.500L14.700 28.200L5 19L18.200 17.200Z
s Y 3 M24 6L29.500 17.800L42 19.500L33 28.400L35.200 40.800L24 34.500L12.800 40.800L15 28.400L6 19.500L18.500 17.800Z
s O 2.8 M16 23L19.500 22.300L21 19''',
  ),
  'percent': (
    Tint.leaf,
    '''
c 20 27 16 O
c 20 27 12.400 Y
s O 3.200 M25.200 21.800L14.800 32.200
c 15 22 2.600 O
c 25 32 2.600 O
s H 4.400 M38.500 23V7M31.500 13.500L38.500 6.500L45.500 13.500''',
  ),
  'undo': (
    Tint.leaf,
    '''
c 27 28 14 O
c 27 28 10.500 Y
s O 2.8 M27 23V33
s B 3.6 M14 5L6.500 11.500L14 18M7.500 11.500H26''',
  ),
  'car': (
    Tint.sky,
    '''
p R M4 29C4 24.500 7 23.500 10.500 23L15.500 12H31L38 22.500C42.500 23 44 25 44 29V35H4Z
p C M17.500 15H22.500V22.500H14Z
p C M25.500 15H29.800L34.500 22.500H25.500Z
c 14 35 5.500 N
c 14 35 2.200 C
c 34 35 5.500 N
c 34 35 2.200 C
c 41.500 28 1.600 Y''',
  ),
  'bike': (
    Tint.leaf,
    '''
c 10.500 34 7 N
c 10.500 34 3.200 C
c 37.500 34 7 N
c 37.500 34 3.200 C
s L 3.400 M33 20L37.500 33M31 12L34 21M25.500 11H32
p R M8 30C10 23 17 20 23 24L33 20L34 27L28 36H17C17 31 13 29 8 30Z
r 9 17.500 15 5 2.500 N''',
  ),
  'taxi': (
    Tint.sky,
    '''
r 19 5.500 9 6 1.500 R
p G M10.500 23L15.500 11H31L38 23Z
p Y M4 29C4 24.500 7 23 10.500 22.500H38C42.500 23 44 25 44 29V35H4Z
p C M17.500 14H22.500V22.500H13.800Z
p C M25.500 14H29.800L34.800 22.500H25.500Z
c 14 35 5.500 N
c 14 35 2.200 C
c 34 35 5.500 N
c 34 35 2.200 C''',
  ),
  'movie': (
    Tint.coral,
    '''
r 6 18 36 24 3.500 N
r 6 8.500 36 8 2 C -7
s N 4 M13 9.500L17 17M22 8.500L26 15.500M31 7.500L35 14.500
p Y M20.500 24.500V35.500L30 30Z''',
  ),
  'music': (
    Tint.coral,
    '''
s B 3.600 M17 36V11L38 6V31
s B 6.500 M18.500 13L36.500 8.500
e 12.500 36 6 4.800 R -15
e 33.500 31 6 4.800 R -15''',
  ),
  'book': (
    Tint.sky,
    '''
p B M24 12C18 7.500 11 7.500 4 9.500V39C11 37 18 37 24 41Z
p S M24 12C30 7.500 37 7.500 44 9.500V39C37 37 30 37 24 41Z
s W 2.4 M9.500 17C13 16.200 16 16.700 19 18.500M9.500 24C13 23.200 16 23.700 19 25.500
s W 2.4 M38.500 17C35 16.200 32 16.700 29 18.500M38.500 24C35 23.200 32 23.700 29 25.500''',
  ),
  'sport': (
    Tint.leaf,
    '''
r 12 21.500 24 5 0 L
r 4 16 6 16 3 D
r 38 16 6 16 3 D
r 8.500 11 7.500 26 3.500 R
r 32 11 7.500 26 3.500 R''',
  ),
  'medicine': (
    Tint.sky,
    '''
r 5 15.500 38 17 8.500 Y -45
p R M24 12L36 24L39 21C42.300 17.700 42.300 12.300 39 9C35.700 5.700 30.300 5.700 27 9Z
s W 2.600 M31.500 11.500C33.500 10 36 10.500 37 12.500''',
  ),
  'baby': (
    Tint.coral,
    '''
p O M18.500 13C18.500 8.500 21.500 9 21.500 5H26.500C26.500 9 29.500 8.500 29.500 13Z
r 14 17 20 26 6 W
p S M14 27H34V37C34 41 32 43 28 43H20C16 43 14 41 14 37Z
r 12 12 24 6 3 B
s L 2 M28 23H31M28 33H31''',
  ),
  'tools': (
    Tint.yellow,
    '''
r 21 13 6 31 3 T -38
p L M8 18L24 5C29 5 33 8 35.500 13L30.500 16L27.500 14L14.500 25Z
s L 3 M8.500 18.500L14.500 25''',
  ),
  'plant': (
    Tint.leaf,
    '''
s H 3 M24 29V15
p G M24 24C24 14 16 9 7.500 10.500C7.500 19.500 15 25.500 24 24Z
p H M24 18C24 9.500 31 4.500 40 6C40 14.500 33 20 24 18Z
p R M13 29H35L31.500 43H16.500Z
r 11 26 26 6 2.500 D''',
  ),
  'computer': (
    Tint.sky,
    '''
r 8 7 32 25 3.500 N
r 11 10 26 18.500 1.500 S
s W 2.6 M19 16L15.500 19.500L19 23M29 16L32.500 19.500L29 23
p L M3 34H45L42 40H6Z''',
  ),
  'drink': (
    Tint.coral,
    '''
c 35 10 6.500 O
c 35 10 3.800 Y
p W M6 9H42L24 28Z
p R M11.500 14.800H36.500L24 28Z
s L 3 M24 28V41M15 41.500H33''',
  ),
  'tax': (
    Tint.yellow,
    '''
r 9 19 6 18 0 C
r 21 19 6 18 0 C
r 33 19 6 18 0 C
p R M24 5L44 18H4Z
c 24 13.500 2.500 Y
r 5 17 38 4.500 1 D
r 4 37 40 5.500 1.500 L''',
  ),
  'delivery': (
    Tint.leaf,
    '''
c 11 37 6 N
c 11 37 2.600 C
c 38 37 6 N
c 38 37 2.600 C
s L 3.200 M33 20L38 36M31 13L34 22M26 12H32
p G M7 34C8 28 14 26 22 29L32 23L34 31L28 39H18C18 35 13 32 7 34Z
r 4 9 18 16 2.500 R
r 11 9 4 7 0 Y''',
  ),
  'burger': (
    Tint.yellow,
    '''
p O M7 20C7 10 15 7 24 7C33 7 41 10 41 20Z
e 17 13.500 1.800 1.100 W -20
e 25 11.500 1.800 1.100 W
e 32 14 1.800 1.100 W 20
r 7 28 34 6 2.700 U
p Y M9 27H39L31 32L27 28Z
p G M5 22H43C43.500 26 39 27.500 37 25C34 28.500 31 28.500 28 25C25 28.500 22 28.500 19 25C16 28.500 13 28.500 11 25C9 27.500 4.500 26 5 22Z
p O M7 35H41C41 40 38 42 35 42H13C10 42 7 40 7 35Z''',
  ),
  'bread': (
    Tint.yellow,
    '''
p U M6 21C2 11 11 7 16 8H33C40 7 46 13 42 21V38C42 40 41 41 39 41H9C7 41 6 40 6 38Z
p Y M10 19.500C7.500 13.500 13 11 16 11.500H32C38 11 41 16 38 19.500V37.500H10Z
s O 2.800 M17 18V26M24 18V26M31 18V26''',
  ),
  'fruit': (
    Tint.coral,
    '''
p R M24 15C29 11 41 12 41 24C41 35 34 43 29 43C27 43 26 42 24 42C22 42 21 43 19 43C14 43 7 35 7 24C7 12 19 11 24 15Z
s U 3 M24 15C24 10 25 7 27 5
p G M27 11C28 5 34 3 39 4.500C38 10 33 13 27 11Z
s W 2.600 M13 23C13 20 15 18 17.500 17.500''',
  ),
  'dessert': (
    Tint.sky,
    '''
p R M13 27H35L31.500 43H16.500Z
s D 2.200 M20 31L21 39M28 31L27 39
p K M10 28C5 23 10 18 14 18C14 12 19 9 24 9C29 9 34 12 34 18C38 18 43 23 38 28Z
s W 2.600 M18 17C21 20 27 20 30 17
c 24 7 4 R''',
  ),
  'iceCream': (
    Tint.coral,
    '''
p T M14 22H34L24 45Z
s U 1.800 M18.500 23L27 37M29.500 23L21 37
c 17 18 8 K
c 31 18 8 C
c 24 11 8 R
c 21.500 8.500 1.800 W''',
  ),
  'beer': (
    Tint.sky,
    '''
s L 3.600 M32 20H37C39 20 40 21 40 23V31C40 33 39 34 37 34H32
r 9 14 24 29 3 O
s Y 3 M15.500 24V36M21 24V36M26.500 24V36
c 13 13 5.500 W
c 21 10 6.500 W
c 29 13 5.500 W
r 8 12 26 6 3 W''',
  ),
  'bus': (
    Tint.yellow,
    '''
r 5 9 38 28 4 R
r 9 14 8.500 9 1.500 C
r 19.500 14 8.500 9 1.500 C
r 30 14 9.500 13 1.500 C
r 5 29 38 3 0 D
r 39.500 31 3.500 3 1 Y
c 14 37 5.500 N
c 14 37 2.200 C
c 34 37 5.500 N
c 34 37 2.200 C''',
  ),
  'bicycle': (
    Tint.leaf,
    '''
s B 2.800 M19.500 32C19.500 43.500 2.500 43.500 2.500 32C2.500 20.500 19.500 20.500 19.500 32Z
s B 2.800 M45.500 32C45.500 43.500 28.500 43.500 28.500 32C28.500 20.500 45.500 20.500 45.500 32Z
s R 3 M11 32L18 19H33L24 32H11M24 32L16.500 14.500M37 32L31.500 12.500H36
s B 3.400 M13 14H20''',
  ),
  'parking': (
    Tint.sky,
    '''
r 6 6 36 36 8 B
s W 5 M19 35V14H25C34 14 34 26.500 25 26.500H19''',
  ),
  'road': (
    Tint.leaf,
    '''
p L M17 5H31L44 43H4Z
s W 3 M24 10V15M24 21V27M24 33V40
s Y 2.400 M14.500 12L6.500 39M33.500 12L41.500 39''',
  ),
  'garage': (
    Tint.yellow,
    '''
p R M4 21C4 16.500 7 15.500 10.500 15L15.500 5H31L38 14.500C42.500 15 44 17 44 21V27H4Z
p C M17.500 8H22.500V14.500H14Z
p C M25.500 8H29.800L34.500 14.500H25.500Z
c 14 27 5 N
c 14 27 2 C
c 34 27 5 N
c 34 27 2 C
r 4 33 40 3.500 1.500 L
r 21.500 35 5 8 0 L
r 13 41 22 3.500 1.500 L''',
  ),
  'boat': (
    Tint.sky,
    '''
r 23 4 2.600 25 1 U
p W M22 7V27H8Z
p Y M27 10L40 27H27Z
p R M4 30H44L38 41H11Z
s B 3 M4 43C8 39.500 13 45.500 18 43C23 40.500 27 45.500 32 43C36 41 40 45 44 43''',
  ),
  'hotel': (
    Tint.sky,
    '''
r 4 9 4 33 2 U
r 40 24 4 18 2 U
r 6 29 37 9 1 T
r 10 20 11 9 3 W
p R M19 22H36C39 22 41 24 41 27V31H19Z
c 34 11 5.500 Y''',
  ),
  'luggage': (
    Tint.coral,
    '''
s L 3 M18 12V6H30V12
r 8 11 32 29 5 B
r 13.500 11 3.500 29 0 S
r 31 11 3.500 29 0 S
c 15 42 2.600 N
c 33 42 2.600 N
r 20.500 21 7 8 2 Y''',
  ),
  'key': (
    Tint.sky,
    '''
s O 7 M21 23L39 41M31 33L36 28
c 15 16 11 O
c 13 14 4 W''',
  ),
  'water': (
    Tint.sky,
    '''
p B M24 4C31 14 39 21 39 30C39 38.500 32 44 24 44C16 44 9 38.500 9 30C9 21 17 14 24 4Z
s W 3 M16 30C16 34 19 37 22.500 37.500''',
  ),
  'internet': (
    Tint.leaf,
    '''
s B 3.600 M14.500 12.500C19.500 7 28.500 7 33.500 12.500
s B 3.600 M19 18.500C21.500 15.500 26.500 15.500 29 18.500
c 24 23.500 2.400 B
s L 3 M10 29V17M38 29V17
r 5 28 38 13 4 N
c 12.500 34.500 2.200 G
c 19 34.500 2.200 Y
s L 2.600 M28 34.500H37''',
  ),
  'sofa': (
    Tint.coral,
    '''
r 8 11 32 20 6 R
r 11 25 26 12 2 K
r 3 20 9 19 4 D
r 36 20 9 19 4 D
r 7 38 4 5 1 U
r 37 38 4 5 1 U''',
  ),
  'laundry': (
    Tint.leaf,
    '''
r 7 4 34 40 4 W
r 7 4 34 9 4 L
c 13.500 8.500 1.900 Y
s C 2.400 M28 8.500H36
c 24 28 11.500 N
c 24 28 8.500 S
p B M15.500 28C18 25 21 31 25 28.500C28 26.500 30 27 32.500 28C32.500 33.500 28 36.500 24 36.500C20 36.500 15.500 33.500 15.500 28Z''',
  ),
  'cleaning': (
    Tint.yellow,
    '''
p R M13 5H28C31 5 33 7 33 11L27 12V16H16V12C13 11 13 8 13 5Z
p B M15 16H28C33 20 34 25 34 30V41C34 42.500 33 43.500 31.500 43.500H13.500C12 43.500 11 42.500 11 41V30C11 25 12 20 15 16Z
r 11 27 23 9 0 W
s S 2.600 M38 6L43 4M38 10.500H44M38 15L43 17''',
  ),
  'fan': (
    Tint.sky,
    '''
s L 3.600 M24 32V41M15 42H33
c 24 19 16 B
c 24 19 13.500 S
p W M24 19C18 14 19 8 25 7C30 8 28 14 24 19Z
p W M24 19C31 16 36 20 34.500 25C31 28.500 27 24 24 19Z
p W M24 19C23 26 17 29 13.500 25.500C12 20 18 18 24 19Z
c 24 19 3.200 N''',
  ),
  'clothes': (
    Tint.coral,
    '''
p B M16 6L5 13L9 23L13 21V42H35V21L39 23L43 13L32 6C30 11 18 11 16 6Z
r 13 25 22 4 0 Y
r 13 32 22 4 0 C''',
  ),
  'shoes': (
    Tint.yellow,
    '''
p R M5 16C9 21 14 19 17 13L30 25C34 28 43 27 43 35H5Z
r 4 34 40 6 3 W
s W 2.600 M18.500 22L22.500 18M23.500 26.500L27.500 22.500''',
  ),
  'gem': (
    Tint.coral,
    '''
p S M13 8H35L45 20L24 43L3 20Z
p B M3 20H17L24 43Z
p B M35 8L45 20H31Z
p W M17 20L24 8L31 20Z''',
  ),
  'dentist': (
    Tint.sky,
    '''
p W M24 11C29 7 40 7 40 19C40 28 36 43 32 43C28 43 29 31 24 31C19 31 20 43 16 43C12 43 8 28 8 19C8 7 19 7 24 11Z
s S 2.800 M14 20C14 16.500 15.500 14.500 18.500 14''',
  ),
  'hospital': (
    Tint.leaf,
    '''
r 8 14 32 28 2 W
r 15 5 18 14 2.500 R
r 22.100 7.500 3.800 9 0.500 W
r 19.500 10.100 9 3.800 0.500 W
r 13 23 6 6 1 S
r 29 23 6 6 1 S
r 20 30 8 12 1 B
r 5 41 38 3 1.500 L''',
  ),
  'glasses': (
    Tint.yellow,
    '''
s R 3 M21.500 27C23 25 25 25 26.500 27M5 25L9 12H12M43 25L39 12H36
c 13 29 10 R
c 13 29 7 S
c 35 29 10 R
c 35 29 7 S
s W 2.200 M9.500 28L12 25.500M31.500 28L34 25.500''',
  ),
  'insurance': (
    Tint.leaf,
    '''
p B M24 4L41 10V23C41 34 33 41 24 45C15 41 7 34 7 23V10Z
p S M24 4V45C15 41 7 34 7 23V10Z
s W 4.400 M16 24L22 30L33 18''',
  ),
  'haircut': (
    Tint.coral,
    '''
s L 4.400 M33 5L18 30M15 5L30 30
c 14 36 7.500 B
c 14 36 3.600 C
c 34 36 7.500 B
c 34 36 3.600 C
c 24 20 2 Y''',
  ),
  'ticket': (
    Tint.coral,
    '''
p Y M5 12H43V20C38 20 38 28 43 28V36H5V28C10 28 10 20 5 20Z
s O 2.600 M31 16V18M31 23V25M31 30V32
s D 3 M14 20H25M14 27H21''',
  ),
  'camera': (
    Tint.leaf,
    '''
p L M17 8H31L34 14H14Z
r 4 13 40 27 5 N
r 4 19 40 4 0 R
c 24 27 10.500 C
c 24 27 7.500 B
c 21.500 24.500 2.200 W
c 38 16.200 1.700 Y''',
  ),
  'ball': (
    Tint.leaf,
    '''
c 24 24 19 W
p N M24 16L31.500 21.500L28.700 30.500H19.300L16.500 21.500Z
s N 2.600 M24 16V7M31.500 21.500L40 18.500M28.700 30.500L34 38.500M19.300 30.500L14 38.500M16.500 21.500L8 18.500''',
  ),
  'paint': (
    Tint.yellow,
    '''
p T M24 6C36 6 44 14 44 23C44 31 37 31 33 30C28 29 26 33 29 36C32 40 28 42 24 42C12 42 4 34 4 24C4 14 13 6 24 6Z
c 13 21 3.600 R
c 21.500 13.500 3.600 Y
c 32 15 3.600 S
c 13.500 31 3.600 G''',
  ),
  'beach': (
    Tint.sky,
    '''
p Y M3 43C10 35 38 35 45 43Z
s U 3 M27 8L21 39
p R M7 24C8 9 21 2 32 6C42 10 45 21 40 31Z
p W M18 26.500C19 15 24 8 32 6C35 14 34 21 29.500 29Z''',
  ),
  'temple': (
    Tint.yellow,
    '''
p O M24 2L27.500 14H20.500Z
p O M24 9L39 24H9Z
p R M24 12L36 24H12Z
p O M24 18L45 32H3Z
p D M24 21L40 31.500H8Z
r 9 32 30 9 0 C
r 19.500 33 9 8 1 U
r 13 32 3.500 9 0 O
r 31.500 32 3.500 9 0 O
r 4 40 40 4 1.500 L''',
  ),
  'wedding': (
    Tint.coral,
    '''
s O 4 M42 30C42 44 21 44 21 30C21 16 42 16 42 30Z
s Y 4 M27 30C27 44 6 44 6 30C6 16 27 16 27 30Z
p S M11.500 5H21.500L25 10L16.500 19L8 10Z
p W M13 10L16.500 5L20 10L16.500 19Z''',
  ),
  'party': (
    Tint.sky,
    '''
s L 2 M16 26C18 33 23 36 23 44M33 24C31 32 24 36 24 44
e 32 14 9 11 B
e 16 16 9.500 11.500 R
s W 2.600 M10.500 14C11 11.500 12 10.500 13.500 9.500
p D M16 26L19 30H13Z
p N M32 24L35 28H29Z''',
  ),
  'toy': (
    Tint.yellow,
    '''
c 11.500 12 6.500 U
c 36.500 12 6.500 U
c 11.500 12 3.200 K
c 36.500 12 3.200 K
c 24 25 17.500 T
e 24 31.500 8.500 6.500 C
c 17 22 2.200 N
c 31 22 2.200 N
e 24 28.500 2.800 2 N
s N 1.800 M24 30V32C22.500 34.500 20.500 34 20 33M24 32C25.500 34.500 27.500 34 28 33''',
  ),
  'flower': (
    Tint.leaf,
    '''
s H 3 M24 26V44
p G M24 42C17 42 13 37 12 32C19 31 24 35 24 42Z
c 24 9 6 K
c 33 15.500 6 K
c 29.500 25 6 K
c 18.500 25 6 K
c 15 15.500 6 K
c 24 17.500 5.500 Y''',
  ),
  'lottery': (
    Tint.sky,
    '''
r 4 10 40 28 3 W
r 4 10 40 8 3 R
r 4 15 40 3 0 R
s B 2.800 M10 23H15L12 30M19 23H24L21 30M28 23H33L30 30
c 38.500 26.500 3 Y
s L 2.200 M10 34H27''',
  ),
  'coins': (
    Tint.leaf,
    '''
r 5 36 21 7 3 O
r 6 30 21 7 3 Y
r 5 24 21 7 3 O
r 6 18 21 7 3 Y
r 5 12 21 7 3 O
c 35 32 11 O
c 35 32 7.800 Y
s O 2.800 M35 28V36''',
  ),
  'trophy': (
    Tint.sky,
    '''
s O 3.400 M13 11H6C6 19 9 23 15 24M35 11H42C42 19 39 23 33 24
r 22 27 4 11 0 O
p Y M12 6H36V18C36 26 31 31 24 31C17 31 12 26 12 18Z
r 14 37 20 6 2 U
s W 2.800 M17.500 11V18''',
  ),
  'flag': (
    Tint.leaf,
    '''
r 8 4 3.600 40 1.800 U
r 11 7 31 24 0.500 W
r 11 7 31 4 0 R
r 11 27 31 4 0 R
r 11 15 31 8 0 N''',
  ),
  'cashback': (
    Tint.yellow,
    '''
s G 3.800 M8 25C8 11 23 4 34 11M35 4V11.500H27.500
s G 3.800 M40 23C40 37 25 44 14 37M13 44V36.500H20.500
c 24 24 10.500 O
c 24 24 7.500 Y
s O 2.600 M24 20V28''',
  ),
  'truck': (
    Tint.coral,
    '''
r 3 11 26 24 2 B
p Y M31 18H38L45 26V35H31Z
p C M34 21H37L41 26.500H34Z
r 3 33 42 4 1 L
c 12 37 5.500 N
c 12 37 2.200 C
c 36 37 5.500 N
c 36 37 2.200 C''',
  ),
  'megaphone': (
    Tint.sky,
    '''
s L 4.400 M14 28L17 40
p R M10 18L36 7V37L10 28Z
r 4 17 11 12 3 D
r 34 5 5 34 2.500 O
s Y 3 M43.500 16V28''',
  ),
  'farm': (
    Tint.yellow,
    '''
s H 2.800 M24 44C23 30 24 18 32 7
p G M24 43C13 41 8 33 8 24C17 27 24 33 24 43Z
e 33 7 2.900 5.200 O 35
e 24.500 12 2.900 5.200 O -20
e 34 15 2.900 5.200 O 60
e 20.500 20 2.900 5.200 O -25
e 31.500 23.500 2.900 5.200 O 60''',
  ),
  'other': (
    Tint.sky,
    '''
c 11.500 24 5 R
c 24 24 5 Y
c 36.500 24 5 B''',
  ),
  // Not categories.
  'transfer': (
    Tint.sky,
    '''
s B 4 M8 17H38M30.500 9.500L38.500 17L30.500 24.500
s R 4 M40 32H10M17.500 24.500L9.500 32L17.500 39.500''',
  ),
  'correction': (
    Tint.yellow,
    '''
s U 3.4 M15 42H33
s L 3.2 M24 9V41
s L 1.8 M9 17L4 29M9 17L14 29M39 12L34 24M39 12L44 24
s T 3.2 M9 17L39 12
p B M2 28.500H16C16 33 13 36 9 36C5 36 2 33 2 28.500Z
p Y M32 23.500H46C46 28 43 31 39 31C35 31 32 28 32 23.500Z
c 24 9 3.6 R''',
  ),
  'edit': (
    Tint.yellow,
    '''
r 19 4 11 28 2 Y 40
r 19 4 11 6 2 R 40
p C M9.500 29L18 36L7 41Z
p N M8.300 35.500L12 38.700L7 41Z
s L 3 M24 43H42''',
  ),
  'hide': (
    Tint.leaf,
    '''
p W M3 24C10 12 38 12 45 24C38 36 10 36 3 24Z
c 24 24 8.500 B
c 24 24 4 N
s R 4 M9 40L39 8''',
  ),
  'show': (
    Tint.leaf,
    '''
p W M3 24C10 12 38 12 45 24C38 36 10 36 3 24Z
c 24 24 8.500 B
c 24 24 4 N
c 27 21 1.800 W''',
  ),
  'skip': (
    Tint.sky,
    '''
p B M6 11L22 24L6 37Z
p B M21 11L37 24L21 37Z
r 37 11 5 26 2 D''',
  ),
  'tick': (
    Tint.coral,
    '''
c 24 24 19 R
s W 5 M15 24.500L21.500 31L33.500 18''',
  ),
  'untick': (
    Tint.sky,
    '''
c 24 24 19 D
c 24 24 14 W''',
  ),
  'list': (
    Tint.yellow,
    '''
r 9 6 30 37 4 W
r 17 3 14 7 3 B
c 16.500 19 2.600 R
c 16.500 27 2.600 Y
c 16.500 35 2.600 L
s D 3 M22 19H33M22 27H33M22 35H30''',
  ),
  'bin': (
    Tint.coral,
    '''
p R M10 15H38L35 44H13Z
r 6 10 36 6 2.500 D
r 18 4 12 7 2.500 D
s W 2.800 M19 22V37M29 22V37''',
  ),
  'payExtra': (
    Tint.yellow,
    '''
c 20 28 15 O
c 20 28 11.500 Y
s O 2.800 M20 22V34
c 35 13 9 R
s W 3 M35 8.500V17.500M30.500 13H39.500''',
  ),
  'payOff': (
    Tint.leaf,
    '''
c 20 28 15 O
c 20 28 11.500 Y
s O 2.800 M20 22V34
c 35 13 9 G
s W 3 M30.500 13.500L33.800 16.800L39.500 10''',
  ),
  'loan': (
    Tint.sky,
    '''
r 6 4 27 37 3 W
s L 2.400 M12 12H27M12 18H27M12 24H20
s R 2.400 M12 33C14 29.500 16 36 18.500 32.500C20.500 29.500 21.500 35 24 32.500
c 34.500 33 10.500 O
c 34.500 33 7.500 Y
s O 2.600 M34.500 28.500V37.500''',
  ),
  'person': (
    Tint.sky,
    '''
p R M10 43C10 32 16 27 24 27C32 27 38 32 38 43Z
c 24 17 8.500 T
p U M15.500 16C15.500 6 32.500 6 32.500 16C28.500 15 25.500 13 24 10.500C22.500 13 19.500 15 15.500 16Z''',
  ),
  'split': (
    Tint.coral,
    '''
p W M5 6H21L18 14L22 22L18 30L21 42L13 39L5 42Z
p W M26 6H43V42L35 39L27 42L24 30L28 22L24 14Z
s R 3 M9 13H15M31 13H38
s L 2.400 M9 21H15M31 21H38
s Y 3 M9 30H15M31 30H38''',
  ),
  'cash': (
    Tint.leaf,
    '''
r 8 8 36 20 3 H
r 3 14 37 21 3 G
c 21.500 24.500 6 C
c 34 35 9 O
c 34 35 6.200 Y
s O 2.400 M34 31.500V38.500''',
  ),
  'bank': (
    Tint.sky,
    '''
r 9 19 6 18 0 C
r 21 19 6 18 0 C
r 33 19 6 18 0 C
p B M24 5L44 18H4Z
c 24 13.500 2.500 Y
r 5 17 38 4.500 1 N
r 4 37 40 5.500 1.500 N''',
  ),
  'eWallet': (
    Tint.coral,
    '''
r 10 4 23 40 5 N
r 12.500 8 18 29 2 R
r 19 39 5 2 1 C
c 34 30 9.500 O
c 34 30 6.500 Y
s O 2.400 M34 26.500V33.500''',
  ),
  'savings': (
    Tint.coral,
    '''
r 13 34 6 8 2 D
r 28 34 6 8 2 D
p K M30 10L37 8V16Z
e 23 26 17 13 K
r 37 22 7 9 3 K
s D 2.600 M7 24C3.500 24 3 20 5.500 19
r 18 15.500 10 2.600 1.300 N
c 33 22 1.900 N
c 23 8 5 O
c 23 8 3.200 Y''',
  ),
  'credit': (
    Tint.yellow,
    '''
r 3 10 42 29 5 B
r 3 16 42 7 0 N
r 8 28.500 9 6 1.500 Y
c 33.500 31.500 3.800 R
c 38 31.500 3.800 O''',
  ),
  'investment': (
    Tint.leaf,
    '''
r 6 29 8 13 2 S
r 20 21 8 21 2 S
r 34 13 8 29 2 B
s R 3.400 M6 21L18 12L25 15L38 5M30.500 5H38.500V12.500''',
  ),
  'wallet': (
    Tint.yellow,
    '''
p G M12 12L33 5L36 14H12Z
r 5 11 38 30 5 T
p U M5 17H43V16C43 13 41 11 38 11H10C7 11 5 13 5 16Z
r 30 22 15 10 4 U
c 36 27 2.200 Y''',
  ),
  'gold': (
    Tint.yellow,
    '''
p O M17 8H31L36 23H12Z
p Y M18 8H30L32 17H16Z
p O M7 25H21L26 41H2Z
p Y M8 25H20L22 34H6Z
p O M27 25H41L46 41H22Z
p Y M28 25H40L42 34H26Z
s W 2.400 M21 12H25M11 29H15M31 29H35''',
  ),
  'thing': (
    Tint.leaf,
    '''
p T M6 17H42V40H6Z
p U M6 17L12 8H36L42 17Z
r 20 8 8 19 1 Y
s W 2.600 M11 34H17''',
  ),
};

final _drawn = <String, Drawing>{};

/// What a category can have a picture of, in the order they are offered.
enum PictureGroup {
  food([
    'food', 'cafe', 'basket', 'delivery', 'burger', 'bread', 'fruit', //
    'dessert', 'iceCream', 'drink', 'beer',
  ]),
  travel([
    'train', 'bus', 'taxi', 'car', 'bike', 'bicycle', 'fuel', 'parking', //
    'road', 'garage', 'flight', 'boat', 'hotel', 'luggage',
  ]),
  home([
    'home', 'key', 'bolt', 'water', 'internet', 'phone', 'sofa', 'fan', //
    'laundry', 'cleaning', 'tools', 'plant',
  ]),
  shopping([
    'bag', 'clothes', 'shoes', 'gem', 'spa', 'haircut', 'computer', 'sell', //
  ]),
  health([
    'health', 'medicine', 'hospital', 'dentist', 'glasses', 'insurance', //
    'sport',
  ]),
  fun([
    'game', 'movie', 'music', 'ticket', 'ball', 'camera', 'paint', 'beach', //
    'book', 'repeat',
  ]),
  family([
    'family', 'baby', 'toy', 'pet', 'school', 'gift', 'party', 'wedding', //
    'flower', 'temple',
  ]),
  money([
    'payments', 'coins', 'star', 'percent', 'undo', 'cashback', 'lottery', //
    'trophy', 'receipt', 'tax', 'flag', 'work', 'store', 'truck',
    'megaphone', 'farm', 'other',
  ]);

  const PictureGroup(this.pictures);

  final List<String> pictures;
}

/// Every picture a category can have.
final categoryPictures = [
  for (final group in PictureGroup.values) ...group.pictures,
];

/// Every picture there is, for looking at them all.
final allPictures = [..._pictures.keys];

/// One of the pictures, or the mark of a bank or app. Unknown names show the dots of "other".
class Art extends StatelessWidget {
  const Art(this.name, {super.key, this.size = 28, this.tinted = false});

  final String name;
  final double size;

  /// Puts the picture on a round patch of its own quiet colour.
  final bool tinted;

  @override
  Widget build(BuildContext context) {
    // A mark is a tile already.
    if (brandOf(name) case final brand?) return Mark(brand, size: size);
    final key = _pictures.containsKey(name) ? name : 'other';
    final (tint, source) = _pictures[key]!;
    final picture = CustomPaint(
      size: Size.square(tinted ? size * 0.66 : size),
      painter: _ArtPainter(_drawn[key] ??= Drawing(source)),
    );
    if (!tinted) return picture;
    final t = context.colors.tints;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: switch (tint) {
          Tint.coral => t.coral,
          Tint.yellow => t.yellow,
          Tint.sky => t.sky,
          Tint.leaf => t.leaf,
        },
      ),
      child: picture,
    );
  }
}

class _ArtPainter extends CustomPainter {
  const _ArtPainter(this.drawing);

  final Drawing drawing;

  @override
  void paint(Canvas canvas, Size size) => drawing.paint(canvas, size.width);

  @override
  bool shouldRepaint(_ArtPainter old) => old.drawing != drawing;
}
