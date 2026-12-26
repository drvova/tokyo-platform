import { type Pictures } from './canvas'
import { pictures as signs } from './signArt'
import { pictures as vending } from './vendingArt'
import { pictures as posters } from './posterArt'
import { pictures as gates } from './gateArt'
import { pictures as city } from './cityArt'
import { pictures as train } from './trainArt'
import { pictures as plants } from './plantArt'

// Everything that model/ asks for by name.
export const pictures:Pictures={...signs,...vending,...posters,...gates,...city,...train,...plants}
