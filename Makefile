DOCKER_COMPOSE := docker compose -f docker-compose.yml

DOCKER_COMPOSE_L1_FEP_NETWORK := l1-fep-network
DOCKER_COMPOSE_AGGLAYER_PROVER := agglayer-prover

RUN_L1_FEP_NETWORK := $(DOCKER_COMPOSE) up -d $(DOCKER_COMPOSE_L1_FEP_NETWORK)
RUN_AGGLAYER_PROVER := $(DOCKER_COMPOSE) up -d $(DOCKER_COMPOSE_AGGLAYER_PROVER)

STOP := $(DOCKER_COMPOSE) down --remove-orphans

.ONESHELL:
SHELL := /bin/bash

.PHONY: run-fep
run-fep: ## runs all services
	$(RUN_L1_FEP_NETWORK)
	$(RUN_AGGLAYER_PROVER)

.PHONY: run-fep-network
run-fep-network: ## Runs the l1 fep network
	$(RUN_L1_FEP_NETWORK)

.PHONY: run-agglayer-prover
run-agglayer-prover: ## Runs the agglayer prover
	$(RUN_AGGLAYER_PROVER)

.PHONY: stop
stop: ## Stops all services
	$(STOP)

.PHONY: fund-accounts 
fund-accounts:
	set -euo pipefail
	mkdir -p /tmp/fund-scripts
	cd /tmp/fund-scripts
	curl -O https://raw.githubusercontent.com/agglayer/optimism-package/refs/heads/overlay/main/static_files/scripts/fund.sh
	chmod +x fund.sh
	export DEPLOYER_PRIVATE_KEY="0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80"
	export FUND_PRIVATE_KEY="0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80"
	export FUND_VALUE="10ether"
	export L1_RPC_URL="http://localhost:8545"
	# Fix hardcoded paths in the script
	sed -i 's|/network-data|.|g' fund.sh
	sed -i 's|--priority-gas-price 1gwei|--gas-price 1gwei|g' fund.sh
	./fund.sh 2151908
	jq . ./wallets.json

.PHONY: op-deployer
op-deployer:
	set -euo pipefail
	$(RUN_L1_FEP_NETWORK)
	sleep 3
	$(MAKE) fund-accounts
	# Clean up
	docker rm -f op-deployer >/dev/null 2>&1 || true
	# Create tmp working dir
	rm -rf /tmp/op-deployer-output
	mkdir -p /tmp/op-deployer-output
	cd /tmp/op-deployer-output
	# Run the container and keep it running with volume mount
	docker run -u root --name op-deployer europe-west2-docker.pkg.dev/prj-polygonlabs-devtools-dev/public/op-deployer:v0.5.1-cdk
	docker cp op-deployer:. /tmp/op-deployer-output
	docker rm -f op-deployer
	# Init op-deployer env
	cd /tmp/op-deployer-output
	cp /tmp/op-deployer-output/usr/local/bin/op-deployer /tmp/op-deployer-output
	./op-deployer init --intent-config-type custom --l1-chain-id 1337 --l2-chain-ids 2151908 --workdir ./
	# Create intent file
	cat > /tmp/op-deployer-output/intent.toml << 'EOF'
	configType = "custom"
	fundDevAccounts = false
	l1ChainID = 1337
	l1ContractsLocator = "embedded"
	l2ContractsLocator = "embedded"
	[superchainRoles]
	ProtocolVersionsOwner = "0x8943545177806ED17B9F23F0a21ee5948eCaa776"
	SuperchainGuardian = "0x8943545177806ED17B9F23F0a21ee5948eCaa776"
	SuperchainProxyAdminOwner = "0x8943545177806ED17B9F23F0a21ee5948eCaa776"
	Challenger = "0xAF4186A3A3cE26558CbD335AD0c616D6F997072d"
	[[chains]]
	id = "0x000000000000000000000000000000000000000000000000000000000020d5e4"
	baseFeeVaultRecipient = "0x8943545177806ED17B9F23F0a21ee5948eCaa776"
	eip1559Denominator = 50
	eip1559DenominatorCanyon = 250
	eip1559Elasticity = 6
	gasLimit = 60000000
	l1FeeVaultRecipient = "0x8943545177806ED17B9F23F0a21ee5948eCaa776"
	operatorFeeConstant = 0
	operatorFeeScalar = 0
	sequencerFeeVaultRecipient = "0x8943545177806ED17B9F23F0a21ee5948eCaa776"
	minBaseFee = 0
	daFootprintGasScalar = 0
	[chains.roles]
		batcher = "0x6bd90c2a1AE00384AD9F4BcD76310F54A9CcdA11"
		challenger = "0xAF4186A3A3cE26558CbD335AD0c616D6F997072d"
		l1ProxyAdminOwner = "0x8943545177806ED17B9F23F0a21ee5948eCaa776"
		l2ProxyAdminOwner = "0x8943545177806ED17B9F23F0a21ee5948eCaa776"
		proposer = "0xDFfA3C478Be83a91286c04721d2e5DF9A133b93F"
		systemConfigOwner = "0x8943545177806ED17B9F23F0a21ee5948eCaa776"
		unsafeBlockSigner = "0x8545C053457e96305221aF08d14B4eF641D0ab18"
	EOF

	cast send --rpc-url http://localhost:8545 --private-key 0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80 0x8943545177806ED17B9F23F0a21ee5948eCaa776 --value 50ether
	cast send --rpc-url http://localhost:8545 --private-key 0xbcdf20249abf0ed6d944c0288fad489e33f66b3960d9e6229c1cd214ed3bbe31 0x3fab184622dc19b6109349b94811493bf2a45362 --value 10ether
	# Bootstrap: deploy deterministic deployer
	tx_hash=$$(cast rpc --rpc-url http://localhost:8545 eth_sendRawTransaction 0xf8a58085174876e800830186a08080b853604580600e600039806000f350fe7fffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffe03601600081602082378035828234f58015156039578182fd5b8082525050506014600cf31ba02222222222222222222222222222222222222222222222222222222222222222a02222222222222222222222222222222222222222222222222222222222222222 | jq -r '.')
	deterministic_deployer=$$(cast receipt $${tx_hash} --json | jq -r .contractAddress)
	echo "deterministic deployer: $${deterministic_deployer}"

	echo "{}" > predeployed_allocs.json
	./op-deployer apply --l1-rpc-url http://localhost:8545 --private-key 0xbcdf20249abf0ed6d944c0288fad489e33f66b3960d9e6229c1cd214ed3bbe31 --workdir ./ --predeployed-file ./predeployed_allocs.json
	# Generate genesis.json
	./op-deployer inspect genesis 2151908 --workdir ./ > ./genesis-2151908.json
	# Generate rollup.json
	./op-deployer inspect rollup 2151908 --workdir ./ > ./rollup-2151908.json
