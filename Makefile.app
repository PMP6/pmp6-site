##----------------------------------------------------------------------
## DISCLAIMER
##
## This file contains the rules to make an Eliom project. The project is
## configured through the variables in the file Makefile.options.
##----------------------------------------------------------------------

##----------------------------------------------------------------------
## General

.PHONY: all byte opt

all: byte opt

SEXP_FILE         := $(PROJECT_NAME).sexp

##----------------------------------------------------------------------
## Testing

.PHONY: test.byte test.opt

test.byte: byte
	PMP6_CONFIG_FILE=$(SEXP_FILE) dune exec server/main.bc

test.opt: opt
	PMP6_CONFIG_FILE=$(SEXP_FILE) dune exec --profile=release server/main.exe

##----------------------------------------------------------------------
## Installing

.PHONY: check-instance install install-unit install.byte install.opt install.static install.etc

check-instance:
	@case "$(INSTANCE)" in prod|beta) ;; *) \
		echo "Error: INSTANCE must be 'prod' or 'beta' (in Makefile.local or on the command line)" >&2; \
		exit 1 ;; \
	esac

install-unit: check-instance
	install -m 644 pmp6-site.service /etc/systemd/system/$(PROJECT_INSTANCE).service

install: install.opt

install.byte: check-instance install.etc install.static install-unit | $(PREFIX)bin
	install -m 755 _build/default/server/main.bc $(PREFIX)bin/$(PROJECT_INSTANCE)

install.opt: check-instance install.etc install.static install-unit | $(PREFIX)bin
	install -m 755 _build/default/server/main.exe $(PREFIX)bin/$(PROJECT_INSTANCE)

install.static: check-instance | $(PREFIX)$(STATICFILESDIR) $(PREFIX)$(ELIOMSTATICDIR)
	cp -r $(LOCAL_STATIC)/* $(PREFIX)$(STATICFILESDIR)
	[ -z $(WWWUSER) ] || chown -R $(WWWUSER):$(WWWGROUP) $(PREFIX)$(STATICFILESDIR)
	install -m 644 $(addprefix -o ,$(WWWUSER)) $(addprefix -g ,$(WWWGROUP)) _build/default/client/$(PROJECT_NAME).js $(PREFIX)$(ELIOMSTATICDIR)

install.etc: check-instance $(SEXP_FILE) | $(PREFIX)$(ETCDIR)
	install -m 640 $(addprefix -g ,$(WWWGROUP)) -t $(PREFIX)$(ETCDIR) $(SEXP_FILE)

$(addprefix $(PREFIX),$(ETCDIR) bin): | check-instance
	install -d $@

$(addprefix $(PREFIX),$(STATICFILESDIR) $(ELIOMSTATICDIR)): | check-instance
	install $(addprefix -o ,$(WWWUSER)) $(addprefix -g ,$(WWWGROUP)) -d $@

##----------------------------------------------------------------------
## Compilation

byte:
	dune build @byte

opt:
	dune build --profile=release @opt

##----------------------------------------------------------------------
## Management CLI

include Makefile.manage

##----------------------------------------------------------------------
## Clean up

.PHONY: clean

clean:
	dune clean
	-rm -rf local

##----------------------------------------------------------------------
## Format

.PHONY: fmt

fmt:
	dune fmt
