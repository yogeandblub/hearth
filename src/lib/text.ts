/** "Limes are", "Salmon fillets are", "Coconut milk is" */
export const isAre = (name: string) => `${name} ${/s$/i.test(name) ? 'are' : 'is'}`
